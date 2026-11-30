import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { decryptPayload, encryptPayload } from "../_shared/rest_crypto.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-encrypted, x-encryption",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Expose-Headers": "X-Encrypted, X-Encryption",
};

const DATE_YYYY_MM_DD_RE = /^\d{4}-\d{2}-\d{2}$/;
const PIN_RE = /^\d{6}$/;
const SHA256_HEX_RE = /^[0-9a-f]{64}$/i;
const MAX_FAILED_RESET_ATTEMPTS = 5;
const RESET_LOCKOUT_WINDOW_MS = 15 * 60 * 1000;

const failedResetAttempts = new Map<
  string,
  { count: number; resetAt: number }
>();

function jsonResponse(
  body: Record<string, unknown>,
  status: number,
  extraHeaders: Record<string, string> = {},
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json",
      ...extraHeaders,
    },
  });
}

function normalizeIdPhoneBase(raw: string): string {
  const digits = raw.replace(/\D/g, "");
  if (digits.startsWith("62")) return digits.slice(2);
  if (digits.startsWith("0")) return digits.slice(1);
  return digits;
}

function isLockedOut(profileId: string, now: number): number | null {
  const entry = failedResetAttempts.get(profileId);
  if (!entry) return null;
  if (now >= entry.resetAt) {
    failedResetAttempts.delete(profileId);
    return null;
  }
  if (entry.count >= MAX_FAILED_RESET_ATTEMPTS) {
    return Math.max(1, Math.ceil((entry.resetAt - now) / 1000));
  }
  return null;
}

function recordFailedAttempt(profileId: string, now: number): number | null {
  const existing = failedResetAttempts.get(profileId);
  if (!existing || now >= existing.resetAt) {
    failedResetAttempts.set(profileId, {
      count: 1,
      resetAt: now + RESET_LOCKOUT_WINDOW_MS,
    });
    return null;
  }
  existing.count += 1;
  if (existing.count >= MAX_FAILED_RESET_ATTEMPTS) {
    return Math.max(1, Math.ceil((existing.resetAt - now) / 1000));
  }
  return null;
}

Deno.serve(async (req) => {
  // Handle CORS preflight
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  try {
    // 1. Ambil JWT dari Authorization header
    const authHeader = req.headers.get("Authorization");
    if (!authHeader || !authHeader.startsWith("Bearer ")) {
      return jsonResponse({ error: "Missing or invalid Authorization header" }, 401);
    }
    const userJwt = authHeader.slice(7).trim();
    if (!userJwt) {
      return jsonResponse({ error: "Missing or invalid Authorization header" }, 401);
    }

    // PIN-related request data must never be accepted as plaintext.
    if (req.headers.get("X-Encrypted") !== "1") {
      return jsonResponse({ error: "Encrypted request body required" }, 400);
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
      return jsonResponse({ error: "Invalid or tampered encrypted payload" }, 400);
    }
    const {
      profile_id,
      phone,
      new_pin_hash,
      new_pin,
      allow_same_pin,
      birth_date,
    } = body as {
      profile_id?: string;
      phone?: string;
      new_pin_hash?: string;
      new_pin?: string;
      allow_same_pin?: boolean;
      birth_date?: string;
    };

    const rawProfileId = (profile_id ?? "").trim();
    const rawPhone = (phone ?? "").trim();
    const trimmedBirthDate = typeof birth_date === "string" ? birth_date.trim() : "";

    if ((!rawProfileId && !rawPhone) || !new_pin_hash || !new_pin) {
      return jsonResponse(
        {
          error:
            "Missing required fields: (profile_id or phone), new_pin_hash, new_pin",
        },
        400,
      );
    }

    if (!PIN_RE.test(new_pin) || !SHA256_HEX_RE.test(new_pin_hash)) {
      return jsonResponse(
        { error: "Invalid PIN or PIN hash format" },
        400,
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

    // Session-less calls (Forgot PIN before real SMS/WA OTP is wired) MUST provide
    // a valid YYYY-MM-DD birth_date before looking up or updating any profile.
    if (!hasActiveSession && !DATE_YYYY_MM_DD_RE.test(trimmedBirthDate)) {
      return jsonResponse(
        { error: "Birth date verification required" },
        403,
      );
    }

    // 4. Resolve target profile by profile_id or normalized phone server-side.
    let resolvedProfile: {
      id: string;
      pin_hash: string | null;
      birth_date: string | null;
    } | null = null;
    if (rawProfileId) {
      const { data: byId } = await supabaseAdmin
        .from("profiles")
        .select("id, pin_hash, birth_date")
        .eq("id", rawProfileId)
        .maybeSingle();
      if (byId) {
        resolvedProfile = {
          id: String(byId.id),
          pin_hash: byId.pin_hash as string | null,
          birth_date: byId.birth_date as string | null,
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
          .select("id, pin_hash, birth_date")
          .in("phone", variants)
          .limit(1);
        if (byVariants && byVariants.length > 0) {
          resolvedProfile = {
            id: String(byVariants[0].id),
            pin_hash: byVariants[0].pin_hash as string | null,
            birth_date: byVariants[0].birth_date as string | null,
          };
        } else {
          const { data: allRows } = await supabaseAdmin
            .from("profiles")
            .select("id, phone, pin_hash, birth_date");
          const match = (allRows ?? []).find(
            (row) => normalizeIdPhoneBase(String(row.phone ?? "")) === base,
          );
          if (match) {
            resolvedProfile = {
              id: String(match.id),
              pin_hash: match.pin_hash as string | null,
              birth_date: match.birth_date as string | null,
            };
          }
        }
      }
    }

    if (!resolvedProfile) {
      return jsonResponse({ error: "Profile not found" }, 404);
    }

    const resolvedProfileId = resolvedProfile.id;

    if (hasActiveSession && userData.user.id !== resolvedProfileId) {
      return jsonResponse(
        { error: "Forbidden: cannot update another user's PIN" },
        403,
      );
    }

    if (!hasActiveSession) {
      const now = Date.now();
      const retryAfter = isLockedOut(resolvedProfileId, now);
      if (retryAfter !== null) {
        return jsonResponse(
          { error: "Too many failed verification attempts", retry_after: retryAfter },
          429,
          { "Retry-After": String(retryAfter) },
        );
      }

      const storedBirthDate = resolvedProfile.birth_date
        ? String(resolvedProfile.birth_date).slice(0, 10)
        : "";
      if (!storedBirthDate || storedBirthDate !== trimmedBirthDate) {
        const lockSeconds = recordFailedAttempt(resolvedProfileId, now);
        if (lockSeconds !== null) {
          return jsonResponse(
            { error: "Too many failed verification attempts", retry_after: lockSeconds },
            429,
            { "Retry-After": String(lockSeconds) },
          );
        }
        return jsonResponse({ error: "Birth date verification failed" }, 403);
      }
      failedResetAttempts.delete(resolvedProfileId);
    }

    const oldPinHash = resolvedProfile.pin_hash ?? "";
    if (allow_same_pin === false && oldPinHash !== "" && oldPinHash === new_pin_hash) {
      return jsonResponse({ error: "sameAsOldPin" }, 400);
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
      return jsonResponse(
        {
          error: "Failed to update profile PIN",
          detail: profileUpdateError?.message,
        },
        500,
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

      return jsonResponse(
        {
          error: "Failed to sync PIN to auth password — profile rolled back",
          detail: authUpdateError.message,
        },
        500,
      );
    }

    const responseEnvelope = await encryptPayload({
      success: true,
      ...(hasActiveSession ? { profile: updatedProfile } : {}),
    });
    return jsonResponse(responseEnvelope, 200, {
      "X-Encrypted": "1",
      "X-Encryption": "AES-256-CBC",
    });
  } catch (err) {
    console.error("Unexpected error:", err);
    return jsonResponse({ error: "Internal server error" }, 500);
  }
});
