import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const ALLOWED_METHODS = new Set([
  "GET",
  "POST",
  "PUT",
  "PATCH",
  "DELETE",
  "HEAD",
]);
// Control characters except tab/newline stripped before logging or storing.
// deno-lint-ignore no-control-regex
const CONTROL_CHARS_RE = /[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f]/g;
const RATE_WINDOW_MS = 60_000;
const MAX_LOGS_PER_MINUTE = 30;
const MAX_DUPLICATE_LOGS_PER_MINUTE = 5;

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

function sanitizeText(raw: unknown, maxLen: number): string {
  if (typeof raw !== "string") return "";
  return raw.replace(CONTROL_CHARS_RE, " ").trim().slice(0, maxLen);
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  const authHeader = req.headers.get("Authorization") ?? "";
  if (!authHeader.startsWith("Bearer ") || !authHeader.slice(7).trim()) {
    return jsonResponse({ error: "Unauthorized" }, 401);
  }

  try {
    const body = await req.json() as {
      source?: unknown;
      method?: unknown;
      path?: unknown;
      status_code?: unknown;
      message?: unknown;
      platform?: unknown;
    };

    const method = sanitizeText(body.method, 10).toUpperCase();
    const path = sanitizeText(body.path, 200);
    const statusCode = body.status_code;
    const message = sanitizeText(body.message, 500) || null;
    const platform = sanitizeText(body.platform, 32).toLowerCase() || null;

    if (
      body.source !== "flutter_client" ||
      !ALLOWED_METHODS.has(method) ||
      !path.startsWith("/") ||
      typeof statusCode !== "number" ||
      !Number.isInteger(statusCode) ||
      statusCode < 500 ||
      statusCode > 599
    ) {
      return jsonResponse({ error: "Invalid 5xx log payload" }, 400);
    }

    const receivedAt = new Date().toISOString();
    const windowStart = new Date(Date.now() - RATE_WINDOW_MS).toISOString();

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !serviceRoleKey) {
      console.warn(
        "SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY not set; skipping DB insert",
      );
      return jsonResponse({ error: "Error log storage is not configured" }, 503);
    }

    const supabase = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false },
    });

    const [{ count: totalCount, error: totalErr }, { count: dupCount, error: dupErr }] =
      await Promise.all([
        supabase
          .from("error_logs")
          .select("id", { count: "exact", head: true })
          .gte("received_at", windowStart),
        supabase
          .from("error_logs")
          .select("id", { count: "exact", head: true })
          .gte("received_at", windowStart)
          .eq("method", method)
          .eq("path", path)
          .eq("status_code", statusCode),
      ]);

    if (totalErr || dupErr) {
      console.error(
        "error_logs rate-limit query failed:",
        totalErr?.message ?? dupErr?.message,
      );
      return jsonResponse({ error: "Could not process error log" }, 500);
    }

    if (
      (totalCount ?? 0) >= MAX_LOGS_PER_MINUTE ||
      (dupCount ?? 0) >= MAX_DUPLICATE_LOGS_PER_MINUTE
    ) {
      return jsonResponse(
        { error: "Rate limit exceeded", retry_after: 60 },
        429,
        { "Retry-After": "60" },
      );
    }

    console.error(
      "Client received server 5xx:",
      JSON.stringify({
        source: "flutter_client",
        method,
        path,
        status_code: statusCode,
        platform,
        received_at: receivedAt,
      }),
    );

    const { error: insertError } = await supabase
      .from("error_logs")
      .insert({
        source: "flutter_client",
        method,
        path,
        status_code: statusCode,
        message,
        platform,
        received_at: receivedAt,
      });

    if (insertError) {
      console.error("error_logs insert failed:", insertError.message);
      return jsonResponse({ error: "Could not persist error log" }, 500);
    }

    return jsonResponse({ accepted: true }, 202);
  } catch (error) {
    console.error("Client error log processing failed:", error);
    return jsonResponse({ error: "Invalid request body" }, 400);
  }
});
