// Shared request plumbing for the Edge Functions. The app is a mobile client, so no CORS.
import { createClient, type SupabaseClient, type User } from "npm:@supabase/supabase-js@2";

export const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

export const fail = (status: number, code: string, message: string) =>
  json({ error: { code, message } }, status);

export function admin(): SupabaseClient {
  return createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });
}

/** Verifies the caller's session token with Auth (not just decoded). Returns the user or a 401. */
export async function authenticate(req: Request, db: SupabaseClient): Promise<User | Response> {
  const token = req.headers.get("Authorization")?.replace(/^Bearer\s+/i, "");
  if (!token) return fail(401, "unauthorized", "Please sign in again.");
  const { data, error } = await db.auth.getUser(token);
  if (error || !data.user) return fail(401, "unauthorized", "Please sign in again.");
  return data.user;
}

/** Daily limits per user (D-019). */
export const LIMITS = { meal: 30, workout: 50, summary: 5, quests: 5 } as const;

/** True if a unit was available. Counts per local day, see take_ai_quota in the migration. */
export async function takeQuota(db: SupabaseClient, userId: string, kind: keyof typeof LIMITS) {
  const { data, error } = await db.rpc("take_ai_quota", {
    p_user: userId,
    p_kind: kind,
    p_limit: LIMITS[kind],
  });
  if (error) throw error;
  return data === true;
}

/** Gives the unit back after a provider failure. Best effort; never throws. */
export async function refundQuota(db: SupabaseClient, userId: string, kind: keyof typeof LIMITS) {
  try {
    await db.rpc("refund_ai_quota", { p_user: userId, p_kind: kind });
  } catch (e) {
    console.error("refund failed", e instanceof Error ? e.message : e);
  }
}

/** Reads a small JSON body; null when it is too big or not JSON. */
export async function readJson(req: Request): Promise<Record<string, unknown> | null> {
  if (Number(req.headers.get("content-length") ?? 0) > 8192) return null;
  try {
    const text = await req.text();
    if (text.length > 8192) return null;
    const v = JSON.parse(text);
    return typeof v === "object" && v !== null && !Array.isArray(v) ? v : null;
  } catch {
    return null;
  }
}

export const limitReached = (what: string) =>
  fail(429, "rate_limited", `You've reached today's limit for ${what}. It resets tomorrow.`);
