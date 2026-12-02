import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import {
  applyPaidTransaction,
  corsHeaders,
  getMidtransConfig,
  isPaidStatus,
  jsonResponse,
  midtransAuthHeader,
  normalizeMidtransStatus,
} from "../_shared/midtrans.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  try {
    const authHeader = req.headers.get("Authorization") ?? "";
    if (!authHeader.startsWith("Bearer ")) {
      return jsonResponse({ error: "Unauthorized" }, 401);
    }
    const userJwt = authHeader.slice(7).trim();
    if (!userJwt) {
      return jsonResponse({ error: "Unauthorized" }, 401);
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !serviceRoleKey) {
      return jsonResponse({ error: "server_not_configured" }, 503);
    }

    const supabaseAdmin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const { data: userData, error: userError } = await supabaseAdmin.auth.getUser(
      userJwt,
    );
    const user = userData?.user;
    if (userError || !user) {
      return jsonResponse({ error: "Unauthorized" }, 401);
    }

    const body = await req.json() as { order_id?: string };
    const orderId = String(body.order_id ?? "").trim();
    if (!orderId) {
      return jsonResponse({ error: "order_id_required" }, 400);
    }

    const { data: txRow, error: fetchErr } = await supabaseAdmin
      .from("payment_transactions")
      .select("*")
      .eq("order_id", orderId)
      .eq("user_id", user.id)
      .maybeSingle();

    if (fetchErr || !txRow) {
      return jsonResponse({ error: "order_not_found" }, 404);
    }

    let currentStatus = String(txRow.status);
    const { serverKey, coreBaseUrl } = getMidtransConfig();

    if (currentStatus === "pending" && serverKey) {
      const mtRes = await fetch(
        `${coreBaseUrl}/v2/${encodeURIComponent(orderId)}/status`,
        {
          method: "GET",
          headers: {
            Accept: "application/json",
            Authorization: midtransAuthHeader(serverKey),
          },
        },
      );
      if (mtRes.ok) {
        const mtData = await mtRes.json() as {
          transaction_status?: string;
          fraud_status?: string;
          transaction_id?: string;
        };
        if (mtData.transaction_status) {
          currentStatus = normalizeMidtransStatus(
            mtData.transaction_status,
            mtData.fraud_status,
          );
          await supabaseAdmin
            .from("payment_transactions")
            .update({
              status: currentStatus,
              midtrans_transaction_id:
                mtData.transaction_id ?? txRow.midtrans_transaction_id,
              updated_at: new Date().toISOString(),
            })
            .eq("order_id", orderId);

          if (isPaidStatus(currentStatus)) {
            await applyPaidTransaction(supabaseAdmin, txRow);
          }
        }
      }
    }

    return jsonResponse({
      order_id: orderId,
      status: currentStatus,
      paid: isPaidStatus(currentStatus),
    }, 200);
  } catch (err) {
    console.error("Unexpected midtrans-status error:", err);
    return jsonResponse({ error: "internal_server_error" }, 500);
  }
});
