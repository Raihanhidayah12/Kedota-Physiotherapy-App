import { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2";

export const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

export function jsonResponse(
  body: Record<string, unknown>,
  status: number,
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json",
    },
  });
}

export function getMidtransConfig() {
  const serverKey = Deno.env.get("MIDTRANS_SERVER_KEY")?.trim() ?? "";
  const isProd =
    (Deno.env.get("MIDTRANS_IS_PRODUCTION")?.trim().toLowerCase() ?? "false") ===
    "true";
  return {
    serverKey,
    isProd,
    coreBaseUrl: isProd
      ? "https://api.midtrans.com"
      : "https://api.sandbox.midtrans.com",
    snapBaseUrl: isProd
      ? "https://app.midtrans.com"
      : "https://app.sandbox.midtrans.com",
  };
}

export function midtransAuthHeader(serverKey: string): string {
  return `Basic ${btoa(`${serverKey}:`)}`;
}

export async function sha512Hex(input: string): Promise<string> {
  const data = new TextEncoder().encode(input);
  const digest = await crypto.subtle.digest("SHA-512", data);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

export function constantTimeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

export function normalizeMidtransStatus(
  transactionStatus: string,
  fraudStatus?: string,
): "pending" | "settlement" | "capture" | "expire" | "cancel" | "deny" | "refund" | "failure" {
  const tx = transactionStatus.toLowerCase();
  const fraud = (fraudStatus ?? "").toLowerCase();
  if (tx === "capture") {
    return fraud === "challenge" ? "pending" : fraud === "deny" ? "deny" : "capture";
  }
  if (tx === "settlement") return "settlement";
  if (tx === "pending") return "pending";
  if (tx === "expire") return "expire";
  if (tx === "cancel") return "cancel";
  if (tx === "deny") return "deny";
  if (tx === "refund" || tx === "partial_refund") return "refund";
  return "failure";
}

export function isPaidStatus(status: string): boolean {
  return status === "settlement" || status === "capture";
}

export async function applyPaidTransaction(
  supabaseAdmin: SupabaseClient,
  tx: {
    order_id: string;
    user_id: string;
    reference_type: string;
    reference_id: string | null;
    payment_method: string;
    paid_at?: string | null;
  },
) {
  if (tx.paid_at) {
    return;
  }

  if (
    (tx.reference_type === "appointment" || tx.reference_type === "settlement") &&
    tx.reference_id
  ) {
    const { error } = await supabaseAdmin
      .from("appointments")
      .update({
        payment_status: "paid",
        amount_due: 0,
        payment_method: tx.payment_method,
        updated_at: new Date().toISOString(),
      })
      .eq("id", tx.reference_id)
      .eq("booker_id", tx.user_id);
    if (error) {
      console.error("Failed updating appointment after Midtrans settlement:", error);
    }
  } else if (tx.reference_type === "membership") {
    const planCode = tx.reference_id || "kedota_care_vip";
    const { error } = await supabaseAdmin.rpc("activate_paid_membership", {
      p_user_id: tx.user_id,
      p_payment_method: tx.payment_method,
      p_plan_code: planCode,
    });
    if (error) {
      console.error("Failed activating membership after Midtrans settlement:", error);
    }
  }

  await supabaseAdmin
    .from("payment_transactions")
    .update({
      paid_at: new Date().toISOString(),
      updated_at: new Date().toISOString(),
    })
    .eq("order_id", tx.order_id)
    .is("paid_at", null);
}
