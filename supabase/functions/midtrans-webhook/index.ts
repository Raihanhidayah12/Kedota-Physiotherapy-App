import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import {
  applyPaidTransaction,
  constantTimeEqual,
  corsHeaders,
  getMidtransConfig,
  isPaidStatus,
  jsonResponse,
  normalizeMidtransStatus,
  sha512Hex,
} from "../_shared/midtrans.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  try {
    const { serverKey } = getMidtransConfig();
    if (!serverKey) {
      return jsonResponse({ error: "midtrans_not_configured" }, 503);
    }

    const payload = await req.json() as {
      order_id?: string;
      status_code?: string;
      gross_amount?: string;
      signature_key?: string;
      transaction_status?: string;
      fraud_status?: string;
      transaction_id?: string;
      payment_type?: string;
    };

    const orderId = String(payload.order_id ?? "");
    const statusCode = String(payload.status_code ?? "");
    const grossAmount = String(payload.gross_amount ?? "");
    const signatureKey = String(payload.signature_key ?? "").toLowerCase();

    if (!orderId || !statusCode || !grossAmount || !signatureKey) {
      return jsonResponse({ error: "invalid_webhook_payload" }, 400);
    }

    const expectedSignature = await sha512Hex(
      `${orderId}${statusCode}${grossAmount}${serverKey}`,
    );
    if (!constantTimeEqual(expectedSignature, signatureKey)) {
      return jsonResponse({ error: "invalid_signature" }, 403);
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !serviceRoleKey) {
      return jsonResponse({ error: "server_not_configured" }, 503);
    }

    const supabaseAdmin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const normalizedStatus = normalizeMidtransStatus(
      String(payload.transaction_status ?? "pending"),
      payload.fraud_status,
    );

    const { data: txRow, error: fetchErr } = await supabaseAdmin
      .from("payment_transactions")
      .select("*")
      .eq("order_id", orderId)
      .maybeSingle();

    if (fetchErr || !txRow) {
      console.error("payment_transactions not found for order:", orderId, fetchErr);
      return jsonResponse({ error: "order_not_found" }, 404);
    }

    await supabaseAdmin
      .from("payment_transactions")
      .update({
        status: normalizedStatus,
        midtrans_transaction_id:
          payload.transaction_id ?? txRow.midtrans_transaction_id,
        payment_type: payload.payment_type ?? txRow.payment_type,
        raw_notification: payload,
        updated_at: new Date().toISOString(),
      })
      .eq("order_id", orderId);

    if (isPaidStatus(normalizedStatus)) {
      await applyPaidTransaction(supabaseAdmin, txRow);
    }

    return jsonResponse({ ok: true, status: normalizedStatus }, 200);
  } catch (err) {
    console.error("Unexpected midtrans-webhook error:", err);
    return jsonResponse({ error: "internal_server_error" }, 500);
  }
});
