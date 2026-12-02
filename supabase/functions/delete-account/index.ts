import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(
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
      return jsonResponse({ error: "Server configuration missing" }, 503);
    }

    const supabaseAdmin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const { data: userData, error: userError } = await supabaseAdmin.auth.getUser(
      userJwt,
    );
    const userId = userData?.user?.id;
    if (userError || !userId) {
      return jsonResponse({ error: "Unauthorized" }, 401);
    }

    // Best-effort cleanup of stored profile photos before deleting auth user.
    try {
      const { data: files } = await supabaseAdmin.storage
        .from("profile-photos")
        .list(userId);
      if (files && files.length > 0) {
        const paths = files.map((file) => `${userId}/${file.name}`);
        await supabaseAdmin.storage.from("profile-photos").remove(paths);
      }
    } catch (storageErr) {
      console.warn("Profile photo cleanup warning:", storageErr);
    }

    // Deleting the auth.users record cascades to profiles, appointments,
    // memberships, vouchers, reward events, and AI chat history.
    const { error: deleteError } = await supabaseAdmin.auth.admin.deleteUser(
      userId,
    );
    if (deleteError) {
      console.error("Auth user deletion failed:", deleteError);
      return jsonResponse(
        { error: "Failed to delete account", detail: deleteError.message },
        500,
      );
    }

    return jsonResponse({ success: true }, 200);
  } catch (err) {
    console.error("Unexpected delete-account error:", err);
    return jsonResponse({ error: "Internal server error" }, 500);
  }
});
