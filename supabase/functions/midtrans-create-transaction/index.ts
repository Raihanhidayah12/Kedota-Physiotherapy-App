import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import {
  corsHeaders,
  getMidtransConfig,
  jsonResponse,
  midtransAuthHeader,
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

    const { serverKey, coreBaseUrl, snapBaseUrl } = getMidtransConfig();
    if (!serverKey) {
      return jsonResponse({ error: "midtrans_not_configured" }, 503);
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

    const body = await req.json() as {
      reference_type?: string;
      reference_id?: string | null;
      payment_method?: string;
      gross_amount?: number;
      customer_name?: string;
      customer_email?: string;
      customer_phone?: string;
      item_name?: string;
    };

    const referenceType = (body.reference_type ?? "appointment").toLowerCase();
    if (!["appointment", "settlement", "membership"].includes(referenceType)) {
      return jsonResponse({ error: "invalid_reference_type" }, 400);
    }

    const method = (body.payment_method ?? "qris").toLowerCase().trim();
    const grossAmount = Math.round(Number(body.gross_amount ?? 0));
    if (!Number.isFinite(grossAmount) || grossAmount <= 0) {
      return jsonResponse({ error: "invalid_amount" }, 400);
    }

    const orderId = `KDT-${Date.now()}-${crypto.randomUUID().slice(0, 8).toUpperCase()}`;
    const itemName = (body.item_name ?? "Kedota Physiotherapy").slice(0, 50);
    const customerDetails = {
      first_name: (body.customer_name ?? "Pasien Kedota").slice(0, 50),
      email: body.customer_email || user.email || "patient@kedota.com",
      phone: body.customer_phone || "",
    };

    const authHeaderValue = midtransAuthHeader(serverKey);
    let paymentType = method;
    let qrString: string | null = null;
    let vaNumber: string | null = null;
    let bankCode: string | null = null;
    let deeplinkUrl: string | null = null;
    let snapToken: string | null = null;
    let snapRedirectUrl: string | null = null;
    let midtransTxId: string | null = null;
    let expiredAt: string | null = new Date(
      Date.now() + 10 * 60 * 1000,
    ).toISOString();

    const useCoreApi = [
      "qris",
      "gopay",
      "shopeepay",
      "bca",
      "bni",
      "bri",
      "permata",
      "mandiri",
    ].includes(method);

    if (useCoreApi) {
      const chargePayload: Record<string, unknown> = {
        transaction_details: {
          order_id: orderId,
          gross_amount: grossAmount,
        },
        item_details: [
          {
            id: body.reference_id || referenceType,
            price: grossAmount,
            quantity: 1,
            name: itemName,
          },
        ],
        customer_details: customerDetails,
        custom_expiry: {
          expiry_duration: 10,
          unit: "minute",
        },
      };

      if (method === "qris") {
        chargePayload.payment_type = "qris";
        chargePayload.qris = { acquirer: "gopay" };
      } else if (method === "gopay") {
        chargePayload.payment_type = "gopay";
        chargePayload.gopay = { enable_callback: true };
      } else if (method === "shopeepay") {
        chargePayload.payment_type = "shopeepay";
      } else if (method === "bca" || method === "bni" || method === "bri") {
        chargePayload.payment_type = "bank_transfer";
        chargePayload.bank_transfer = { bank: method };
        bankCode = method.toUpperCase();
      } else if (method === "permata") {
        chargePayload.payment_type = "permata";
        bankCode = "PERMATA";
      } else if (method === "mandiri") {
        chargePayload.payment_type = "echannel";
        chargePayload.echannel = {
          bill_info1: "Kedota",
          bill_info2: "Fisioterapi",
        };
        bankCode = "MANDIRI";
      }

      const mtRes = await fetch(`${coreBaseUrl}/v2/charge`, {
        method: "POST",
        headers: {
          Accept: "application/json",
          "Content-Type": "application/json",
          Authorization: authHeaderValue,
        },
        body: JSON.stringify(chargePayload),
      });

      const mtData = await mtRes.json() as Record<string, unknown>;
      const mtStatusCode = String(mtData.status_code ?? mtRes.status);
      if (!mtRes.ok || !["200", "201"].includes(mtStatusCode)) {
        console.error("Midtrans Core charge failed:", mtData);
        return jsonResponse(
          {
            error: "midtrans_charge_failed",
            detail: String(mtData.status_message ?? "Midtrans error"),
          },
          502,
        );
      }

      paymentType = String(mtData.payment_type ?? method);
      midtransTxId = mtData.transaction_id ? String(mtData.transaction_id) : null;
      if (mtData.expiry_time) {
        const parsedExp = new Date(String(mtData.expiry_time));
        if (!Number.isNaN(parsedExp.getTime())) {
          expiredAt = parsedExp.toISOString();
        }
      }

      if (typeof mtData.qr_string === "string" && mtData.qr_string.trim()) {
        qrString = mtData.qr_string.trim();
      }

      if (Array.isArray(mtData.actions)) {
        for (const rawAct of mtData.actions) {
          const act = rawAct as { name?: string; url?: string };
          if (act.name === "deeplink-redirect" && act.url) {
            deeplinkUrl = act.url;
          }
          if (!snapRedirectUrl && act.name === "generate-qr-code" && act.url) {
            snapRedirectUrl = act.url;
          }
        }
      }

      if (Array.isArray(mtData.va_numbers) && mtData.va_numbers.length > 0) {
        const firstVa = mtData.va_numbers[0] as {
          bank?: string;
          va_number?: string;
        };
        vaNumber = firstVa.va_number ?? null;
        bankCode = firstVa.bank?.toUpperCase() ?? bankCode;
      } else if (typeof mtData.permata_va_number === "string") {
        vaNumber = mtData.permata_va_number;
      } else if (mtData.bill_key && mtData.biller_code) {
        vaNumber = `${mtData.biller_code} ${mtData.bill_key}`;
      }
    } else {
      // OVO, Credit/Debit Card, and other methods use Midtrans Snap hosted UI
      // so raw card credentials are never handled by the mobile client.
      const snapPayload = {
        transaction_details: {
          order_id: orderId,
          gross_amount: grossAmount,
        },
        item_details: [
          {
            id: body.reference_id || referenceType,
            price: grossAmount,
            quantity: 1,
            name: itemName,
          },
        ],
        customer_details: customerDetails,
        expiry: {
          duration: 10,
          unit: "minutes",
        },
      };

      const snapRes = await fetch(`${snapBaseUrl}/snap/v1/transactions`, {
        method: "POST",
        headers: {
          Accept: "application/json",
          "Content-Type": "application/json",
          Authorization: authHeaderValue,
        },
        body: JSON.stringify(snapPayload),
      });

      const snapData = await snapRes.json() as {
        token?: string;
        redirect_url?: string;
        error_messages?: string[];
      };

      if (!snapRes.ok || !snapData.token) {
        console.error("Midtrans Snap failed:", snapData);
        return jsonResponse(
          {
            error: "midtrans_snap_failed",
            detail: snapData.error_messages?.join(", ") ?? "Snap error",
          },
          502,
        );
      }

      paymentType = "snap";
      snapToken = snapData.token;
      snapRedirectUrl = snapData.redirect_url ?? null;
    }

    const { error: insertErr } = await supabaseAdmin
      .from("payment_transactions")
      .insert({
        order_id: orderId,
        user_id: user.id,
        reference_type: referenceType,
        reference_id: body.reference_id ?? null,
        payment_method: method,
        gross_amount: grossAmount,
        status: "pending",
        midtrans_transaction_id: midtransTxId,
        payment_type: paymentType,
        qr_string: qrString,
        va_number: vaNumber,
        bank_code: bankCode,
        deeplink_url: deeplinkUrl,
        snap_token: snapToken,
        snap_redirect_url: snapRedirectUrl,
        expired_at: expiredAt,
      });

    if (insertErr) {
      console.error("Failed storing payment_transactions:", insertErr);
    }

    return jsonResponse({
      order_id: orderId,
      payment_type: paymentType,
      status: "pending",
      qr_string: qrString,
      va_number: vaNumber,
      bank_code: bankCode,
      deeplink_url: deeplinkUrl,
      snap_token: snapToken,
      snap_redirect_url: snapRedirectUrl,
      expired_at: expiredAt,
    }, 200);
  } catch (err) {
    console.error("Unexpected midtrans-create-transaction error:", err);
    return jsonResponse({ error: "internal_server_error" }, 500);
  }
});
