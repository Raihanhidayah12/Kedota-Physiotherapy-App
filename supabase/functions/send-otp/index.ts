import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import {
  corsHeaders,
  generateNumericOtp,
  jsonResponse,
  normalizeIndonesianPhone,
  sha256Hex,
} from "../_shared/otp_utils.ts";

const COOLDOWN_SECONDS = 45;
const WINDOW_MINUTES = 15;
const MAX_SENDS_PER_WINDOW = 5;
const OTP_TTL_SECONDS = 300;

async function sendViaWhatsApp(
  phoneE164: string,
  code: string,
): Promise<{ ok: boolean; configured: boolean; detail?: string }> {
  const accessToken = Deno.env.get("WHATSAPP_ACCESS_TOKEN")?.trim();
  const phoneNumberId = Deno.env.get("WHATSAPP_PHONE_NUMBER_ID")?.trim();
  const templateName =
    Deno.env.get("WHATSAPP_OTP_TEMPLATE_NAME")?.trim() || "otp_verification";
  const templateLang =
    Deno.env.get("WHATSAPP_OTP_TEMPLATE_LANG")?.trim() || "id";

  if (accessToken && phoneNumberId) {
    const waRecipient = phoneE164.replace(/^\+/, "");
    const res = await fetch(
      `https://graph.facebook.com/v20.0/${phoneNumberId}/messages`,
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${accessToken}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          messaging_product: "whatsapp",
          to: waRecipient,
          type: "template",
          template: {
            name: templateName,
            language: { code: templateLang },
            components: [
              {
                type: "body",
                parameters: [{ type: "text", text: code }],
              },
              {
                type: "button",
                sub_type: "url",
                index: "0",
                parameters: [{ type: "text", text: code }],
              },
            ],
          },
        }),
      },
    );
    if (res.ok) return { ok: true, configured: true };
    const text = await res.text();
    console.error("WhatsApp Cloud API failed:", res.status, text);
    return { ok: false, configured: true, detail: text };
  }

  const gatewayUrl = Deno.env.get("WHATSAPP_GATEWAY_URL")?.trim();
  const gatewayToken = Deno.env.get("WHATSAPP_GATEWAY_TOKEN")?.trim();
  if (gatewayUrl && gatewayToken) {
    const waTarget = phoneE164.replace(/^\+/, "");
    const message =
      `Kode OTP Kedota Physiotherapy Anda adalah *${code}*. ` +
      `Berlaku selama 5 menit. Jangan bagikan kode ini kepada siapa pun.`;
    const res = await fetch(gatewayUrl, {
      method: "POST",
      headers: {
        Authorization: gatewayToken,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        target: waTarget,
        phone: waTarget,
        message,
        code,
      }),
    });
    if (res.ok) return { ok: true, configured: true };
    const text = await res.text();
    console.error("WhatsApp Gateway failed:", res.status, text);
    return { ok: false, configured: true, detail: text };
  }

  return { ok: false, configured: false };
}

async function sendViaSms(
  phoneE164: string,
  code: string,
): Promise<{ ok: boolean; configured: boolean; detail?: string }> {
  const twilioSid = Deno.env.get("TWILIO_ACCOUNT_SID")?.trim();
  const twilioToken = Deno.env.get("TWILIO_AUTH_TOKEN")?.trim();
  const twilioFrom = Deno.env.get("TWILIO_FROM_NUMBER")?.trim();
  const twilioMessagingSid = Deno.env.get("TWILIO_MESSAGING_SERVICE_SID")?.trim();

  const smsBody =
    `Kode OTP Kedota Physiotherapy: ${code}. Berlaku 5 menit. Jangan berikan kepada siapa pun.`;

  if (twilioSid && twilioToken && (twilioFrom || twilioMessagingSid)) {
    const form = new URLSearchParams({
      To: phoneE164,
      Body: smsBody,
      ...(twilioMessagingSid
        ? { MessagingServiceSid: twilioMessagingSid }
        : { From: twilioFrom! }),
    });
    const auth = btoa(`${twilioSid}:${twilioToken}`);
    const res = await fetch(
      `https://api.twilio.com/2010-04-01/Accounts/${twilioSid}/Messages.json`,
      {
        method: "POST",
        headers: {
          Authorization: `Basic ${auth}`,
          "Content-Type": "application/x-www-form-urlencoded",
        },
        body: form.toString(),
      },
    );
    if (res.ok) return { ok: true, configured: true };
    const text = await res.text();
    console.error("Twilio SMS failed:", res.status, text);
    return { ok: false, configured: true, detail: text };
  }

  const smsUrl = Deno.env.get("SMS_GATEWAY_URL")?.trim();
  const smsToken = Deno.env.get("SMS_GATEWAY_TOKEN")?.trim();
  if (smsUrl && smsToken) {
    const res = await fetch(smsUrl, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${smsToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        to: phoneE164,
        message: smsBody,
        code,
      }),
    });
    if (res.ok) return { ok: true, configured: true };
    const text = await res.text();
    console.error("SMS Gateway failed:", res.status, text);
    return { ok: false, configured: true, detail: text };
  }

  return { ok: false, configured: false };
}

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
      channel?: string;
      purpose?: string;
      digits?: number;
    };

    const normalizedPhone = normalizeIndonesianPhone(body.phone ?? "");
    if (!normalizedPhone) {
      return jsonResponse({ error: "invalid_phone" }, 400);
    }

    const requestedChannel = (body.channel ?? "auto").toLowerCase();
    if (!["auto", "whatsapp", "sms"].includes(requestedChannel)) {
      return jsonResponse({ error: "invalid_channel" }, 400);
    }

    const purpose = (body.purpose ?? "login").trim() || "login";
    const digits = body.digits === 6 ? 6 : 4;

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !serviceRoleKey) {
      return jsonResponse({ error: "server_not_configured" }, 503);
    }

    const supabaseAdmin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    // App Store / Play Store Reviewer demo phone bypasses external SMS/WA send.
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
      return jsonResponse({
        sent: true,
        channel: requestedChannel === "sms" ? "sms" : "whatsapp",
        expires_in: OTP_TTL_SECONDS,
        demo: true,
      }, 200);
    }

    const now = new Date();
    const windowStart = new Date(
      now.getTime() - WINDOW_MINUTES * 60 * 1000,
    ).toISOString();

    const { data: recentRows, error: recentErr } = await supabaseAdmin
      .from("otp_codes")
      .select("id, created_at")
      .eq("phone", normalizedPhone)
      .eq("purpose", purpose)
      .gte("created_at", windowStart)
      .order("created_at", { ascending: false });

    if (recentErr) {
      console.error("otp_codes rate check failed:", recentErr);
      return jsonResponse({ error: "otp_storage_error" }, 500);
    }

    if (recentRows && recentRows.length > 0) {
      const latestCreated = new Date(recentRows[0].created_at).getTime();
      const elapsedSec = Math.floor((now.getTime() - latestCreated) / 1000);
      if (elapsedSec < COOLDOWN_SECONDS) {
        const retryAfter = COOLDOWN_SECONDS - elapsedSec;
        return jsonResponse(
          { error: "cooldown_active", retry_after: retryAfter },
          429,
          { "Retry-After": String(retryAfter) },
        );
      }
      if (recentRows.length >= MAX_SENDS_PER_WINDOW) {
        return jsonResponse(
          { error: "rate_limited", retry_after: WINDOW_MINUTES * 60 },
          429,
          { "Retry-After": String(WINDOW_MINUTES * 60) },
        );
      }
    }

    const code = generateNumericOtp(digits);
    const codeHash = await sha256Hex(`${normalizedPhone}:${purpose}:${code}`);
    const expiresAt = new Date(
      now.getTime() + OTP_TTL_SECONDS * 1000,
    ).toISOString();

    let usedChannel: "whatsapp" | "sms" =
      requestedChannel === "sms" ? "sms" : "whatsapp";
    let sentOk = false;
    let anyConfigured = false;
    let fallbackUsed = false;

    if (requestedChannel === "whatsapp" || requestedChannel === "auto") {
      const waResult = await sendViaWhatsApp(normalizedPhone, code);
      anyConfigured = anyConfigured || waResult.configured;
      if (waResult.ok) {
        sentOk = true;
        usedChannel = "whatsapp";
      } else if (requestedChannel === "auto") {
        const smsResult = await sendViaSms(normalizedPhone, code);
        anyConfigured = anyConfigured || smsResult.configured;
        if (smsResult.ok) {
          sentOk = true;
          usedChannel = "sms";
          fallbackUsed = waResult.configured;
        }
      }
    } else {
      const smsResult = await sendViaSms(normalizedPhone, code);
      anyConfigured = anyConfigured || smsResult.configured;
      if (smsResult.ok) {
        sentOk = true;
        usedChannel = "sms";
      }
    }

    if (!anyConfigured) {
      return jsonResponse({ error: "otp_provider_not_configured" }, 503);
    }
    if (!sentOk) {
      return jsonResponse({ error: "otp_delivery_failed" }, 502);
    }

    const { error: insertErr } = await supabaseAdmin.from("otp_codes").insert({
      phone: normalizedPhone,
      channel: usedChannel,
      purpose,
      code_hash: codeHash,
      expires_at: expiresAt,
    });

    if (insertErr) {
      console.error("otp_codes insert failed:", insertErr);
      return jsonResponse({ error: "otp_storage_error" }, 500);
    }

    return jsonResponse({
      sent: true,
      channel: usedChannel,
      fallback_used: fallbackUsed,
      expires_in: OTP_TTL_SECONDS,
    }, 200);
  } catch (err) {
    console.error("Unexpected send-otp error:", err);
    return jsonResponse({ error: "internal_server_error" }, 500);
  }
});
