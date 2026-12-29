// NEXORA — Rotating BLE Ephemeral Token Edge Function (Phase 3)
// Actions:
//   1. { action: "issue" }            -> Issues a 15-minute random rotating BLE ID for caller.
//   2. { action: "resolve", tokens }  -> Resolves valid non-expired tokens to minimal public
//                                        profiles ONLY when discovery_enabled = true and no
//                                        block exists in either direction.
//
// Privacy invariants:
//   - Never expose email, phone, raw device address, or exact meter distance.
//   - Never return caller's own profile or blocked profiles.
//   - Uses SUPABASE_SERVICE_ROLE_KEY strictly server-side after JWT verification.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const MAX_TOKENS_PER_RESOLVE = 25;
const MAX_ACTIVE_TOKENS_PER_USER = 5;
const TOKEN_TTL_MS = 15 * 60 * 1000;
const TOKEN_BYTE_LENGTH = 8; // 16 hex chars (compact enough for BLE service data)

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function generateHexToken(): string {
  const bytes = new Uint8Array(TOKEN_BYTE_LENGTH);
  crypto.getRandomValues(bytes);
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

  if (!supabaseUrl || !supabaseAnonKey || !serviceRoleKey) {
    return json({ error: "Server configuration missing" }, 500);
  }

  const authHeader = req.headers.get("Authorization");
  if (!authHeader?.startsWith("Bearer ")) {
    return json({ error: "Missing Authorization header" }, 401);
  }

  const userClient = createClient(supabaseUrl, supabaseAnonKey, {
    global: { headers: { Authorization: authHeader } },
  });

  const {
    data: { user },
    error: userError,
  } = await userClient.auth.getUser();

  if (userError || !user) return json({ error: "Unauthorized" }, 401);

  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  let payload: { action?: string; tokens?: unknown };
  try {
    payload = await req.json();
  } catch {
    return json({ error: "Invalid JSON body" }, 400);
  }

  if (payload.action === "issue") {
    const nowIso = new Date().toISOString();
    const expiresAt = new Date(Date.now() + TOKEN_TTL_MS).toISOString();

    // Opportunistically clean up expired tokens for this user
    await adminClient
      .from("ble_ephemeral_tokens")
      .delete()
      .eq("user_id", user.id)
      .lt("expires_at", nowIso);

    // Cap active tokens per user: prune oldest beyond MAX_ACTIVE_TOKENS_PER_USER - 1
    const { data: activeRows, error: activeError } = await adminClient
      .from("ble_ephemeral_tokens")
      .select("id")
      .eq("user_id", user.id)
      .gte("expires_at", nowIso)
      .order("created_at", { ascending: false });

    if (activeError) {
      return json({ error: "Failed to verify active tokens" }, 500);
    }

    const overflowIds = (activeRows ?? [])
      .slice(MAX_ACTIVE_TOKENS_PER_USER - 1)
      .map((row) => row.id as string);
    if (overflowIds.length > 0) {
      const { error: pruneError } = await adminClient
        .from("ble_ephemeral_tokens")
        .delete()
        .in("id", overflowIds);

      if (pruneError) {
        console.error("Failed to prune overflow BLE tokens", {
          userId: user.id,
          code: pruneError.code,
          message: pruneError.message,
        });
        return json({ error: "Failed to enforce active token limit" }, 500);
      }
    }

    let ephemeralId = generateHexToken();
    let insertError: { code?: string; message?: string } | null = null;

    for (let attempt = 0; attempt < 2; attempt++) {
      const { error } = await adminClient
        .from("ble_ephemeral_tokens")
        .insert({
          user_id: user.id,
          token: ephemeralId,
          expires_at: expiresAt,
        });

      if (!error) {
        insertError = null;
        break;
      }

      insertError = error;
      if (error.code === "23505" && attempt === 0) {
        ephemeralId = generateHexToken();
        continue;
      }
      break;
    }

    if (insertError) return json({ error: "Failed to issue token" }, 500);

    return json({ ephemeralId, expiresAt });
  }

  if (payload.action === "resolve") {
    if (!Array.isArray(payload.tokens)) {
      return json({ error: "tokens must be an array of strings" }, 400);
    }

    const sanitizedTokens = Array.from(
      new Set(
        payload.tokens
          .filter((t): t is string => typeof t === "string")
          .map((t) => t.trim().toLowerCase())
          .filter((t) => /^[0-9a-f]{16}$/.test(t)),
      ),
    ).slice(0, MAX_TOKENS_PER_RESOLVE);

    if (sanitizedTokens.length === 0) return json({ profiles: [] });

    const { data: tokenRows, error: tokenError } = await adminClient
      .from("ble_ephemeral_tokens")
      .select("user_id, expires_at")
      .in("token", sanitizedTokens)
      .gt("expires_at", new Date().toISOString());

    if (tokenError) return json({ error: "Failed to resolve tokens" }, 500);

    const candidateIds = Array.from(
      new Set(
        (tokenRows ?? [])
          .map((row) => row.user_id as string)
          .filter((id) => id !== user.id),
      ),
    );

    if (candidateIds.length === 0) return json({ profiles: [] });

    // Exclude any user blocked in either direction (fail closed on query error)
    const [outgoingBlocks, incomingBlocks] = await Promise.all([
      adminClient
        .from("blocks")
        .select("blocked_id")
        .eq("blocker_id", user.id)
        .in("blocked_id", candidateIds),
      adminClient
        .from("blocks")
        .select("blocker_id")
        .eq("blocked_id", user.id)
        .in("blocker_id", candidateIds),
    ]);

    if (outgoingBlocks.error || incomingBlocks.error) {
      return json({ error: "Failed to verify block status" }, 500);
    }

    const blockedIds = new Set<string>();
    for (const row of outgoingBlocks.data ?? []) {
      blockedIds.add(row.blocked_id as string);
    }
    for (const row of incomingBlocks.data ?? []) {
      blockedIds.add(row.blocker_id as string);
    }

    const allowedIds = candidateIds.filter((id) => !blockedIds.has(id));
    if (allowedIds.length === 0) return json({ profiles: [] });

    const { data: profiles, error: profileError } = await adminClient
      .from("profiles")
      .select("id, display_name, headline, interests, show_approx_presence")
      .in("id", allowedIds)
      .eq("discovery_enabled", true)
      .eq("is_public", true);

    if (profileError) return json({ error: "Failed to load profiles" }, 500);

    return json({ profiles: profiles ?? [] });
  }

  return json({ error: "Unsupported action" }, 400);
});
