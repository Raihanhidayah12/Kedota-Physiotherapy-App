import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { decryptPayload, encryptPayload } from "../_shared/rest_crypto.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-encrypted, x-encryption",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Expose-Headers": "X-Encrypted, X-Encryption",
};

function normalizeIdPhoneBase(raw: string): string {
  const digits = raw.replace(/\D/g, "");
  if (digits.startsWith("62")) return digits.slice(2);
  if (digits.startsWith("0")) return digits.slice(1);
  return digits;
}

Deno.serve(async (req) => {
  // Handle CORS preflight
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders });
  }

  try {
    // 1. Ambil JWT dari Authorization header
    const authHeader = req.headers.get("Authorization");
    if (!authHeader || !authHeader.startsWith("Bearer ")) {
      return new Response(
        JSON.stringify({ error: "Missing or invalid Authorization header" }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }
    const userJwt = authHeader.replace("Bearer ", "");

    // PIN-related request data must never be accepted as plaintext.
    if (req.headers.get("X-Encrypted") !== "1") {
      return new Response(
        JSON.stringify({ error: "Encrypted request body required" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    // 2. Verify and decrypt the signed payload before parsing user data.
    let body: unknown;
    try {
      const envelope = await req.json() as {
        data?: string;
        iv?: string;
        sig?: string;
      };
      body = await decryptPayload(envelope);
    } catch (decryptErr) {
      console.error("Payload decrypt failed:", decryptErr);
      return new Response(
        JSON.stringify({ error: "Invalid or tampered encrypted payload" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }
    const { profile_id, phone, new_pin_hash, new_pin, allow_same_pin } = body as {
      profile_id?: string;
      phone?: string;
      new_pin_hash?: string;
      new_pin?: string;
      allow_same_pin?: boolean;
    };

    const rawProfileId = (profile_id ?? "").trim();
    const rawPhone = (phone ?? "").trim();

    if ((!rawProfileId && !rawPhone) || !new_pin_hash || !new_pin) {
      return new Response(
        JSON.stringify({
          error: "Missing required fields: (profile_id or phone), new_pin_hash, new_pin",
        }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    // 3. Buat admin client — service-role key aman di sini karena ini server-side
    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
      { auth: { autoRefreshToken: false, persistSession: false } },
    );

    const { data: userData, error: userError } = await supabaseAdmin.auth.getUser(userJwt);
    const hasActiveSession = !userError && !!userData?.user;

    // 4. Resolve target profile by profile_id or normalized phone server-side.
    let resolvedProfile: { id: string; pin_hash: string | null } | null = null;
    if (rawProfileId) {
      const { data: byId } = await supabaseAdmin
        .from("profiles")
        .select("id, pin_hash")
        .eq("id", rawProfileId)
        .maybeSingle();
      if (byId) {
        resolvedProfile = {
          id: String(byId.id),
          pin_hash: byId.pin_hash as string | null,
        };
      }
    } else if (rawPhone) {
      const base = normalizeIdPhoneBase(rawPhone);
      if (base) {
        const variants = Array.from(
          new Set([`62${base}`, `+62${base}`, `0${base}`, base, rawPhone]),
        );
        const { data: byVariants } = await supabaseAdmin
          .from("profiles")
          .select("id, pin_hash")
          .in("phone", variants)
          .limit(1);
        if (byVariants && byVariants.length > 0) {
          resolvedProfile = {
            id: String(byVariants[0].id),
            pin_hash: byVariants[0].pin_hash as string | null,
          };
        } else {
          const { data: allRows } = await supabaseAdmin
            .from("profiles")
            .select("id, phone, pin_hash");
          const match = (allRows ?? []).find(
            (row) => normalizeIdPhoneBase(String(row.phone ?? "")) === base,
          );
          if (match) {
            resolvedProfile = {
              id: String(match.id),
              pin_hash: match.pin_hash as string | null,
            };
          }
        }
      }
    }

    if (!resolvedProfile) {
      return new Response(
        JSON.stringify({ error: "Profile not found" }),
        { status: 404, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const resolvedProfileId = resolvedProfile.id;

    // If a valid session exists, prevent updates to another user's profile.
    // Requests without a valid session currently continue for the OTP reset
    // flow; production use requires server-side OTP proof before this step.
    if (hasActiveSession && userData.user.id !== resolvedProfileId) {
      return new Response(
        JSON.stringify({ error: "Forbidden: cannot update another user's PIN" }),
        { status: 403, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const oldPinHash = resolvedProfile.pin_hash ?? "";
    if (allow_same_pin === false && oldPinHash !== "" && oldPinHash === new_pin_hash) {
      return new Response(
        JSON.stringify({ error: "sameAsOldPin" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    // 6. Update pin_hash di tabel profiles
    const { data: updatedProfile, error: profileUpdateError } = await supabaseAdmin
      .from("profiles")
      .update({
        pin_hash: new_pin_hash,
        updated_at: new Date().toISOString(),
      })
      .eq("id", resolvedProfileId)
      .select()
      .single();

    if (profileUpdateError || !updatedProfile) {
      console.error("Profile pin_hash update failed:", profileUpdateError);
      return new Response(
        JSON.stringify({
          error: "Failed to update profile PIN",
          detail: profileUpdateError?.message,
        }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    // 7. Sync password Supabase Auth agar signInWithPassword tetap bisa pakai PIN baru
    const { error: authUpdateError } = await supabaseAdmin.auth.admin.updateUserById(
      resolvedProfileId,
      { password: new_pin },
    );

    if (authUpdateError) {
      console.error("Auth password sync failed:", authUpdateError);

      // Rollback: kembalikan pin_hash lama di profiles
      await supabaseAdmin
        .from("profiles")
        .update({ pin_hash: oldPinHash, updated_at: new Date().toISOString() })
        .eq("id", resolvedProfileId);

      return new Response(
        JSON.stringify({
          error: "Failed to sync PIN to auth password — profile rolled back",
          detail: authUpdateError.message,
        }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const responseEnvelope = await encryptPayload({
      success: true,
      ...(hasActiveSession ? { profile: updatedProfile } : {}),
    });
    return new Response(JSON.stringify(responseEnvelope), {
      status: 200,
      headers: {
        ...corsHeaders,
        "Content-Type": "application/json",
        "X-Encrypted": "1",
        "X-Encryption": "AES-256-CBC",
      },
    });
  } catch (err) {
    console.error("Unexpected error:", err);
    return new Response(
      JSON.stringify({ error: "Internal server error", detail: String(err) }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  }
});
