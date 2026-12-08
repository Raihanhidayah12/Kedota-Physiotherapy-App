import { createClient, type SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2";
import { decryptPayload, encryptPayload } from "../_shared/rest_crypto.ts";

// In-app AI chatbot gateway: Flutter -> ai-chat -> n8n webhook.
// The n8n URL and secret live only in Edge Function secrets, never in the app.

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-encrypted, x-encryption",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Expose-Headers": "X-Encrypted, X-Encryption",
};

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
// Control characters except tab and newline; Postgres rejects NUL in text.
// deno-lint-ignore no-control-regex
const CONTROL_CHARS_RE = /[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f]/g;

const MAX_MESSAGE_CHARS = 1000;
const MAX_REPLY_CHARS = 4000;
const RATE_LIMIT_PER_MINUTE = 5;
const RATE_LIMIT_PER_DAY = 100;
const MAX_CONTEXT_APPOINTMENTS = 5;
const N8N_TIMEOUT_MS = 45_000;
// A user message with no reply after this long is treated as a failed attempt.
const PENDING_RETRY_AFTER_MS = 60_000;

const ACTION_TYPES = new Set(["none", "open_booking", "open_whatsapp_cs"]);
const SERVICE_TYPES = new Set(["Klinik", "Home Care"]);
const CITIES = new Set(["Malang", "Surabaya", "Sidoarjo", "Surakarta", "Yogyakarta"]);

type Language = "id" | "en";
// "wa": the app renders WhatsApp-style markup (*bold*, _italic_, ~strike~).
// Older app versions send nothing and keep getting plain text.
type ReplyFormat = "plain" | "wa";

type ChatInput = {
  conversationId: string | null;
  clientMessageId: string;
  message: string;
  language: Language;
  replyFormat: ReplyFormat;
};

type ChatAction = {
  type: string;
  prefill?: { service_type?: string; city?: string; complaint?: string };
};

type AssistantReply = { reply: string; handover: boolean; action: ChatAction };

type StoredMessage = {
  id: number;
  role: string;
  content: string;
  created_at: string;
  metadata: { handover?: boolean; action?: ChatAction } | null;
};

const MESSAGE_COLUMNS = "id, role, content, created_at, metadata";

function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function fail(status: number, error: string, extra: Record<string, unknown> = {}): Response {
  return json(status, { error, ...extra });
}

function parseInput(body: unknown): ChatInput | { errors: string[] } {
  const b = body && typeof body === "object" ? body as Record<string, unknown> : {};
  const errors: string[] = [];

  const message = typeof b.message === "string"
    ? b.message.replace(CONTROL_CHARS_RE, "").trim()
    : "";
  if (!message || message.length > MAX_MESSAGE_CHARS) errors.push("message");

  const conversationId = b.conversation_id ?? null;
  if (conversationId !== null && (typeof conversationId !== "string" || !UUID_RE.test(conversationId))) {
    errors.push("conversation_id");
  }

  const clientMessageId = b.client_message_id;
  if (typeof clientMessageId !== "string" || !UUID_RE.test(clientMessageId)) {
    errors.push("client_message_id");
  }

  const language = b.language ?? "id";
  if (language !== "id" && language !== "en") errors.push("language");

  if (errors.length) return { errors };
  return {
    conversationId: conversationId as string | null,
    clientMessageId: (clientMessageId as string).toLowerCase(),
    message,
    language: language as Language,
    // Unknown values fall back to plain text rather than failing the chat.
    replyFormat: b.format === "wa" ? "wa" : "plain",
  };
}

/** Returns seconds until the user may send again, or null when under both limits. */
async function rateLimitRetryAfter(admin: SupabaseClient, userId: string): Promise<number | null> {
  const now = Date.now();
  const windows = [
    { ms: 60_000, limit: RATE_LIMIT_PER_MINUTE },
    { ms: 86_400_000, limit: RATE_LIMIT_PER_DAY },
  ];
  let retryAfter: number | null = null;

  for (const window of windows) {
    const { data, count, error } = await admin
      .from("chat_messages")
      .select("created_at", { count: "exact" })
      .eq("user_id", userId)
      .eq("role", "user")
      .gte("created_at", new Date(now - window.ms).toISOString())
      .order("created_at", { ascending: true })
      .limit(1);
    if (error) throw error;
    if ((count ?? 0) >= window.limit) {
      const oldest = data?.[0]?.created_at ? Date.parse(data[0].created_at) : now;
      const seconds = Math.max(1, Math.ceil((oldest + window.ms - now) / 1000));
      retryAfter = Math.max(retryAfter ?? 0, seconds);
    }
  }
  return retryAfter;
}

function wibNow(language: Language): { label: string; date: string } {
  const now = new Date();
  const label = new Intl.DateTimeFormat(language === "en" ? "en-GB" : "id-ID", {
    timeZone: "Asia/Jakarta",
    weekday: "long",
    day: "numeric",
    month: "long",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
    hour12: false,
  }).format(now);
  // en-CA formats as YYYY-MM-DD, matching the appointment_date column.
  const date = new Intl.DateTimeFormat("en-CA", { timeZone: "Asia/Jakarta" }).format(now);
  return { label: `${label} WIB`, date };
}

/**
 * Minimal, non-identifying context for the AI. Reads run with the user's own
 * JWT (RLS) plus an explicit owner filter. Never selects NIK, phone, birth
 * date, address, clinical notes, or other patients' data.
 */
async function loadUpcomingAppointments(
  asUser: SupabaseClient,
  userId: string,
  todayWib: string,
): Promise<Record<string, unknown>[]> {
  const { data, error } = await asUser
    .from("appointments")
    .select(
      "appointment_date, appointment_time, service_type, clinic_name, appointment_status, payment_status, payment_plan, session_count",
    )
    .eq("booker_id", userId)
    .eq("patient_is_self", true)
    .eq("appointment_status", "upcoming")
    .gte("appointment_date", todayWib)
    .order("appointment_date", { ascending: true })
    .order("appointment_time", { ascending: true })
    .limit(MAX_CONTEXT_APPOINTMENTS);
  if (error) {
    // Context is optional; answer without schedules rather than failing the chat.
    console.error("ai-chat: appointment context query failed:", error.message);
    return [];
  }
  return (data ?? []).map((row) => ({
    date: row.appointment_date,
    time: String(row.appointment_time ?? "").slice(0, 5),
    tz: "WIB",
    service_type: row.service_type,
    location: row.clinic_name ?? "",
    status: row.appointment_status,
    payment_status: row.payment_status,
    payment_plan: row.payment_plan,
    session_count: row.session_count,
  }));
}

/** n8n output is untrusted: re-validate before storing or returning it. */
function sanitizeReply(raw: unknown): AssistantReply | null {
  if (!raw || typeof raw !== "object") return null;
  const r = raw as Record<string, unknown>;
  const reply = typeof r.reply === "string" ? r.reply.replace(CONTROL_CHARS_RE, "").trim() : "";
  if (!reply) return null;

  const handover = r.handover === true;
  const rawAction = r.action && typeof r.action === "object" ? r.action as Record<string, unknown> : {};
  let type = typeof rawAction.type === "string" && ACTION_TYPES.has(rawAction.type) ? rawAction.type : "none";
  if (handover) type = "open_whatsapp_cs";
  else if (type === "open_whatsapp_cs") type = "none";

  const action: ChatAction = { type };
  if (type === "open_booking" && rawAction.prefill && typeof rawAction.prefill === "object") {
    const p = rawAction.prefill as Record<string, unknown>;
    const prefill: NonNullable<ChatAction["prefill"]> = {};
    if (typeof p.service_type === "string" && SERVICE_TYPES.has(p.service_type)) {
      prefill.service_type = p.service_type;
    }
    if (typeof p.city === "string" && CITIES.has(p.city)) prefill.city = p.city;
    if (typeof p.complaint === "string" && p.complaint.trim()) {
      prefill.complaint = p.complaint.replace(CONTROL_CHARS_RE, "").trim().slice(0, 100);
    }
    if (Object.keys(prefill).length) action.prefill = prefill;
  }

  return { reply: reply.slice(0, MAX_REPLY_CHARS), handover, action };
}

async function callN8n(
  url: string,
  secret: string,
  payload: unknown,
): Promise<{ ok: true; reply: AssistantReply } | { ok: false; timeout: boolean }> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), N8N_TIMEOUT_MS);
  try {
    const res = await fetch(url, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-Kedota-Webhook-Secret": secret },
      body: JSON.stringify(payload),
      signal: controller.signal,
    });
    if (!res.ok) {
      console.error(`ai-chat: n8n responded ${res.status}`);
      await res.body?.cancel();
      return { ok: false, timeout: false };
    }
    const reply = sanitizeReply(await res.json().catch(() => null));
    if (!reply) {
      console.error("ai-chat: n8n returned an invalid reply shape");
      return { ok: false, timeout: false };
    }
    return { ok: true, reply };
  } catch (err) {
    const timeout = err instanceof DOMException && err.name === "AbortError";
    console.error(`ai-chat: n8n request ${timeout ? "timed out" : "failed"}:`, String(err));
    return { ok: false, timeout };
  } finally {
    clearTimeout(timer);
  }
}

async function findReply(admin: SupabaseClient, userMessageId: number): Promise<StoredMessage | null> {
  const { data, error } = await admin
    .from("chat_messages")
    .select(MESSAGE_COLUMNS)
    .eq("reply_to_id", userMessageId)
    .maybeSingle();
  if (error) throw error;
  return data as StoredMessage | null;
}

async function replyResponse(conversationId: string, row: StoredMessage): Promise<Response> {
  const meta = row.metadata ?? {};
  const envelope = await encryptPayload({
    conversation_id: conversationId,
    message: { id: row.id, role: row.role, content: row.content, created_at: row.created_at },
    handover: meta.handover === true,
    action: meta.action ?? { type: "none" },
  });
  return new Response(JSON.stringify(envelope), {
    status: 200,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json",
      "X-Encrypted": "1",
      "X-Encryption": "AES-256-CBC",
    },
  });
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders });
  }
  if (req.method !== "POST") return fail(405, "method_not_allowed");

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const webhookUrl = Deno.env.get("N8N_CHAT_WEBHOOK_URL");
  const webhookSecret = Deno.env.get("N8N_CHAT_WEBHOOK_SECRET");
  if (!supabaseUrl || !anonKey || !serviceRoleKey || !webhookUrl || !webhookSecret) {
    console.error("ai-chat: missing required environment variables");
    return fail(500, "server_misconfigured");
  }

  try {
    // 1. A real signed-in user is required; there is no session-less path.
    const authHeader = req.headers.get("Authorization") ?? "";
    if (!authHeader.startsWith("Bearer ")) return fail(401, "unauthorized");
    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });
    const { data: userData, error: userError } = await admin.auth.getUser(authHeader.slice(7));
    const user = userData?.user;
    if (userError || !user || user.is_anonymous) return fail(401, "unauthorized");

    const asUser = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
      auth: { autoRefreshToken: false, persistSession: false },
    });

    // 2. Verify and decrypt payload before parsing input.
    if (req.headers.get("X-Encrypted") !== "1") {
      return fail(400, "invalid_input", { fields: ["encryption"] });
    }
    const envelope = await req.json().catch(() => null);
    let body: unknown = null;
    try {
      if (!envelope || typeof envelope !== "object") {
        return fail(400, "invalid_input", { fields: ["encryption"] });
      }
      body = await decryptPayload(envelope as { data?: string; iv?: string; sig?: string });
    } catch (decryptErr) {
      console.error(
        "ai-chat: payload decrypt failed:",
        decryptErr instanceof Error ? decryptErr.message : String(decryptErr),
      );
      return fail(400, "invalid_input", { fields: ["encryption"] });
    }
    const input = parseInput(body);
    if ("errors" in input) return fail(400, "invalid_input", { fields: input.errors });

    // 3. Account must be active.
    const { data: profile, error: profileError } = await asUser
      .from("profiles")
      .select("full_name, status")
      .eq("id", user.id)
      .maybeSingle();
    if (profileError) throw profileError;
    if (profile?.status && profile.status !== "active") return fail(403, "account_inactive");
    const firstName = String(profile?.full_name ?? "").trim().split(/\s+/)[0] || "";

    // 4. Idempotency: the app retries with the same client_message_id.
    const { data: existing, error: existingError } = await admin
      .from("chat_messages")
      .select("id, conversation_id, content, created_at")
      .eq("user_id", user.id)
      .eq("client_message_id", input.clientMessageId)
      .maybeSingle();
    if (existingError) throw existingError;

    let conversationId: string;
    let userMessageId: number;
    let messageText: string;

    if (existing) {
      const stored = await findReply(admin, existing.id);
      if (stored) return await replyResponse(existing.conversation_id, stored);
      if (Date.now() - Date.parse(existing.created_at) < PENDING_RETRY_AFTER_MS) {
        return fail(409, "in_progress");
      }
      // The earlier attempt never got a reply: retry it without a new row.
      conversationId = existing.conversation_id;
      userMessageId = existing.id;
      messageText = existing.content;
    } else {
      // 5. Rate limit (new messages only, so retries are not penalised).
      const retryAfter = await rateLimitRetryAfter(admin, user.id);
      if (retryAfter !== null) return fail(429, "rate_limited", { retry_after: retryAfter });

      // 6. Existing conversation must belong to this user; otherwise start one.
      if (input.conversationId) {
        const { data: conversation, error } = await admin
          .from("chat_conversations")
          .select("id, status")
          .eq("id", input.conversationId)
          .eq("user_id", user.id)
          .maybeSingle();
        if (error) throw error;
        if (!conversation) return fail(404, "conversation_not_found");
        if (conversation.status === "closed") return fail(409, "conversation_closed");
        conversationId = conversation.id;
      } else {
        const { data: conversation, error } = await admin
          .from("chat_conversations")
          .insert({ user_id: user.id })
          .select("id")
          .single();
        if (error) throw error;
        conversationId = conversation.id;
      }

      // 7. Store the user message.
      const { data: inserted, error: insertError } = await admin
        .from("chat_messages")
        .insert({
          conversation_id: conversationId,
          user_id: user.id,
          role: "user",
          content: input.message,
          client_message_id: input.clientMessageId,
        })
        .select("id")
        .single();
      if (insertError) {
        // Same client_message_id raced in from a parallel retry.
        if (insertError.code === "23505") return fail(409, "in_progress");
        throw insertError;
      }
      userMessageId = inserted.id;
      messageText = input.message;
    }

    // 8. Minimal context, then 9. the AI call.
    const now = wibNow(input.language);
    const appointments = await loadUpcomingAppointments(asUser, user.id, now.date);
    const result = await callN8n(webhookUrl, webhookSecret, {
      channel: "app",
      conversation_id: conversationId,
      user: { id: user.id, first_name: firstName, language: input.language },
      message: messageText,
      reply_format: input.replyFormat,
      now_wib: now.label,
      context: { upcoming_appointments: appointments },
    });
    if (!result.ok) {
      return result.timeout ? fail(504, "ai_timeout") : fail(502, "ai_unavailable");
    }

    // 10. Store the reply. The unique reply_to_id index keeps retries from duplicating it.
    const { reply, handover, action } = result.reply;
    const { data: assistant, error: assistantError } = await admin
      .from("chat_messages")
      .insert({
        conversation_id: conversationId,
        user_id: user.id,
        role: "assistant",
        content: reply,
        reply_to_id: userMessageId,
        metadata: { handover, action },
      })
      .select(MESSAGE_COLUMNS)
      .single();
    if (assistantError) {
      if (assistantError.code === "23505") {
        const stored = await findReply(admin, userMessageId);
        if (stored) return await replyResponse(conversationId, stored);
      }
      throw assistantError;
    }

    const { error: touchError } = await admin
      .from("chat_conversations")
      .update({ last_message_at: new Date().toISOString(), ...(handover ? { status: "handover" } : {}) })
      .eq("id", conversationId)
      .eq("user_id", user.id);
    if (touchError) console.error("ai-chat: conversation update failed:", touchError.message);

    // 11. Respond.
    return await replyResponse(conversationId, assistant as StoredMessage);
  } catch (err) {
    console.error("ai-chat: unexpected error:", err instanceof Error ? err.message : String(err));
    return fail(500, "internal_error");
  }
});
