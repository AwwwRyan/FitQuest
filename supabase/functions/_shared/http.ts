// Shared request plumbing for the Edge Functions. The app is a mobile client, so no CORS.
import { createClient, type SupabaseClient, type User } from "npm:@supabase/supabase-js@2";
import type { Play } from "./play.ts";
import { freeSubject, isPro } from "./pro.ts";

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

/** Daily limits for Pro users (D-019). */
export const LIMITS = { meal: 30, workout: 50, summary: 5, quests: 5 } as const;
/** Free tries per rolling 7 days (D-116); free quests always use the rule fallback. */
export const FREE_LIMITS = { meal: 3, workout: 3, summary: 1, quests: 0 } as const;
type Kind = keyof typeof LIMITS;
const WHAT: Record<Kind, string> = { meal: "meal analyses", workout: "workout parsing", summary: "AI summaries", quests: "AI quests" };

/** Which allowance a call used, so a refund goes back to the same one. */
export type Pool = { pro: true } | { pro: false; subject: string; left: number };

/**
 * Takes one AI unit: Pro users from today's limits, everyone else from the weekly free tries.
 * Returns the pool, or the response to send: 429 (Pro limit) or 402 `pro_required` (D-117).
 */
export async function takeQuota(db: SupabaseClient, user: User, kind: Kind, play?: Play): Promise<Pool | Response> {
  if (await isPro(db, user.id, play)) {
    const { data, error } = await db.rpc("take_ai_quota", { p_user: user.id, p_kind: kind, p_limit: LIMITS[kind] });
    if (error) throw error;
    return data === true ? { pro: true } : limitReached(WHAT[kind]);
  }
  const subject = await freeSubject(user);
  if (!subject) return fail(402, "pro_required", "You've used this week's free AI tries. Get QuestFit Pro, or log it by hand.");
  const { data, error } = await db.rpc("take_free_quota", { p_subject: subject, p_kind: kind, p_limit: FREE_LIMITS[kind] });
  if (error) throw error;
  return typeof data === "number" && data >= 0
    ? { pro: false, subject, left: data }
    : fail(402, "pro_required", "You've used this week's free AI tries. Get QuestFit Pro, or log it by hand.");
}

/** `{ free_left }` for a free user's response, so the app can say how many tries are left (D-118). */
export const freeLeft = (pool: Pool) => (pool.pro ? {} : { free_left: pool.left });

/** Gives the unit back after a provider failure. Best effort; never throws. */
export async function refundQuota(db: SupabaseClient, user: User, kind: Kind, pool: Pool) {
  try {
    await (pool.pro
      ? db.rpc("refund_ai_quota", { p_user: user.id, p_kind: kind })
      : db.rpc("refund_free_quota", { p_subject: pool.subject, p_kind: kind }));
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
