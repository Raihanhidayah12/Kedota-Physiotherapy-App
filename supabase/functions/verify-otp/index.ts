import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import {
  constantTimeEqual,
  corsHeaders,
  jsonResponse,
  normalizeIndonesianPhone,
  sha256Hex,
} from "../_shared/otp_utils.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  try {
    const body = await req.json() as {
      phone?: string;
      code?: string;
      purpose?: string;
    };

    const normalizedPhone = normalizeIndonesianPhone(body.phone ?? "");
    const code = (body.code ?? "").trim();
    const purpose = (body.purpose ?? "login").trim() || "login";

    if (!normalizedPhone || !/^\d{4,6}$/.test(code)) {
      return jsonResponse({ verified: false, error: "invalid_input" }, 400);
    }

    // App Store / Play Store Reviewer demo account support.
    const demoPhoneRaw = Deno.env.get("OTP_DEMO_PHONE")?.trim() ?? "";
    const demoCode = Deno.env.get("OTP_DEMO_CODE")?.trim() ?? "";
    const normalizedDemoPhone = demoPhoneRaw
      ? normalizeIndonesianPhone(demoPhoneRaw)
      : null;
    if (
      normalizedDemoPhone &&
      demoCode &&
      normalizedPhone === normalizedDemoPhone
    ) {
      const ok = constantTimeEqual(code, demoCode);
      return jsonResponse(
        ok ? { verified: true, demo: true } : { verified: false, error: "invalid_otp" },
        ok ? 200 : 400,
      );
    }

    const hasWa =
      Boolean(Deno.env.get("WHATSAPP_ACCESS_TOKEN")?.trim() && Deno.env.get("WHATSAPP_PHONE_NUMBER_ID")?.trim()) ||
      Boolean(Deno.env.get("WHATSAPP_GATEWAY_URL")?.trim() && Deno.env.get("WHATSAPP_GATEWAY_TOKEN")?.trim());
    const hasSms =
      Boolean(Deno.env.get("TWILIO_ACCOUNT_SID")?.trim() && Deno.env.get("TWILIO_AUTH_TOKEN")?.trim()) ||
      Boolean(Deno.env.get("SMS_GATEWAY_URL")?.trim() && Deno.env.get("SMS_GATEWAY_TOKEN")?.trim());

    if (!hasWa && !hasSms) {
      return jsonResponse(
        { verified: false, error: "otp_provider_not_configured" },
        503,
      );
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !serviceRoleKey) {
      return jsonResponse({ verified: false, error: "server_not_configured" }, 503);
    }

    const supabaseAdmin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const { data: row, error: fetchErr } = await supabaseAdmin
      .from("otp_codes")
      .select("id, code_hash, attempts, max_attempts, expires_at")
      .eq("phone", normalizedPhone)
      .eq("purpose", purpose)
      .is("consumed_at", null)
      .order("created_at", { ascending: false })
      .limit(1)
      .maybeSingle();

    if (fetchErr) {
      console.error("otp_codes fetch failed:", fetchErr);
      return jsonResponse({ verified: false, error: "otp_storage_error" }, 500);
    }

    if (!row) {
      return jsonResponse({ verified: false, error: "otp_not_found" }, 400);
    }

    if (new Date(row.expires_at).getTime() <= Date.now()) {
      return jsonResponse({ verified: false, error: "otp_expired" }, 400);
    }

    if (row.attempts >= row.max_attempts) {
      return jsonResponse({ verified: false, error: "too_many_attempts" }, 429);
    }

    const candidateHash = await sha256Hex(`${normalizedPhone}:${purpose}:${code}`);
    const matched = constantTimeEqual(candidateHash, String(row.code_hash));

    if (!matched) {
      const nextAttempts = Number(row.attempts) + 1;
      await supabaseAdmin
        .from("otp_codes")
        .update({ attempts: nextAttempts })
        .eq("id", row.id);
      return jsonResponse(
        {
          verified: false,
          error: nextAttempts >= row.max_attempts ? "too_many_attempts" : "invalid_otp",
          attempts_remaining: Math.max(0, Number(row.max_attempts) - nextAttempts),
        },
        nextAttempts >= row.max_attempts ? 429 : 400,
      );
    }

    await supabaseAdmin
      .from("otp_codes")
      .update({ consumed_at: new Date().toISOString() })
      .eq("id", row.id);

    return jsonResponse({ verified: true }, 200);
  } catch (err) {
    console.error("Unexpected verify-otp error:", err);
    return jsonResponse({ verified: false, error: "internal_server_error" }, 500);
  }
});
