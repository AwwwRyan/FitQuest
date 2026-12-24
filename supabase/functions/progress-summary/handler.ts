// POST { range, targets? } -> { insights, period_start, created_at } (API.md "progress-summary", D-017, D-104, D-105)
import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";
import { googlePlay, type Play } from "../_shared/play.ts";
import { askValidated, ProviderError, RateLimitError, route } from "../_shared/ai.ts";
import { admin, authenticate, fail, json, type Pool, readJson, refundQuota, takeQuota } from "../_shared/http.ts";
import { SUMMARY_SYSTEM } from "../_shared/prompts.ts";
import {
  aggregate, comparisonOf, localDate, periodFor, type Range, RANGES, sha256, summaryUserMessage, validateInsights,
  type Weight,
} from "../_shared/progress.ts";
import { type DayTotal, readTargets } from "../_shared/quests.ts";

/** Clients and the AI call, passed in so tests can use fakes. */
export const deps = {
  db: (): SupabaseClient => admin(),
  me: (req: Request): SupabaseClient =>
    createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, {
      auth: { persistSession: false },
      global: { headers: { Authorization: req.headers.get("Authorization")! } },
    }),
  ask: askValidated,
  play: googlePlay as Play,
};

export async function handle(req: Request, d = deps): Promise<Response> {
  if (req.method !== "POST") return fail(405, "bad_request", "POST only.");
  const db = d.db();
  const user = await authenticate(req, db);
  if (user instanceof Response) return user;

  const body = await readJson(req);
  const range = body?.range as Range;
  if (!body || !RANGES.includes(range)) return fail(400, "bad_request", "Pick a range.");
  let targets;
  try {
    targets = readTargets(body.targets);
  } catch {
    return fail(400, "bad_request", "Those targets look wrong.");
  }

  // The caller's own token: RLS and auth.uid() apply to every read (user_id filters too, belt and braces).
  const me = d.me(req);

  let pool: Pool | null = null;
  try {
    const { data: profile, error: pe } = await me.from("profiles").select("timezone, goal").eq("id", user.id).maybeSingle();
    if (pe) throw pe;
    if (!profile) return fail(400, "bad_request", "Set up your profile first.");
    const today = localDate(new Date().toISOString(), profile.timezone);
    const period = periodFor(range, today);
    const cmp = comparisonOf(range, period);

    // One day_totals call per period: a year and the year before would pass its 400-day cap.
    const since = new Date(Date.parse(cmp.start + "T00:00:00Z") - 86400000 * 2).toISOString(); // zone slack
    const [cur, prev, recent, older] = await Promise.all([
      me.rpc("day_totals", { p_from: period.start, p_to: period.end }),
      me.rpc("day_totals", { p_from: cmp.start, p_to: cmp.end }),
      me.from("weight_entries").select("weight_kg, measured_at").eq("user_id", user.id)
        .gte("measured_at", since).order("measured_at").limit(1000),
      me.from("weight_entries").select("weight_kg, measured_at").eq("user_id", user.id)
        .lt("measured_at", since).order("measured_at", { ascending: false }).limit(1),
    ]);
    for (const r of [cur, prev, recent, older]) if (r.error) throw r.error;
    const curDays = cur.data as DayTotal[], prevDays = prev.data as DayTotal[];
    if (!curDays.some((d) => d.logged)) {
      return fail(400, "nothing_logged", "Log something first, then ask for a summary.");
    }
    const weights: Weight[] = [...(older.data ?? []), ...(recent.data ?? [])].map((w) => ({
      day: localDate(w.measured_at, profile.timezone), kg: Number(w.weight_kg),
    }));

    const message = summaryUserMessage(
      profile.goal, range,
      aggregate(curDays, weights, period, today, targets),
      aggregate(prevDays, weights, cmp, today, targets),
    );
    const hash = await sha256(message);
    const COLUMNS = "insights, period_start, created_at, input_hash";
    const cached = await me.from("summaries").select(COLUMNS).eq("user_id", user.id)
      .eq("range", range).eq("period_start", period.start).maybeSingle();
    if (cached.error) throw cached.error;
    if (cached.data?.input_hash === hash) {
      const { input_hash: _h, ...row } = cached.data;
      return json(row);
    }

    const got = await takeQuota(db, user, "summary", d.play);
    if (got instanceof Response) return got;
    pool = got;
    const { value, used } = await d.ask(
      route("workout", false), SUMMARY_SYSTEM, [{ type: "text", text: message }], 2048, validateInsights,
    );
    const saved = await db.from("summaries").upsert({
      user_id: user.id, range, period_start: period.start, input_hash: hash, insights: value,
      ai_provider: used.provider, ai_model: used.model, created_at: new Date().toISOString(),
    }, { onConflict: "user_id,range,period_start" }).select("insights, period_start, created_at").single();
    if (saved.error) throw saved.error;
    return json(saved.data);
  } catch (e) {
    console.error("progress-summary failed", e instanceof Error ? e.message : (e as { code?: string })?.code);
    // Only a provider or network failure is not the user's doing; bad output still costs a unit.
    if (pool && e instanceof ProviderError) await refundQuota(db, user, "summary", pool);
    if (e instanceof RateLimitError) return fail(503, "busy", "Lots of people are using AI right now. Try again in a minute.");
    if (pool) return fail(502, "ai_failed", "We couldn't write a summary right now. Try again later.");
    return fail(500, "server_error", "Something went wrong. Please try again.");
  }
}
