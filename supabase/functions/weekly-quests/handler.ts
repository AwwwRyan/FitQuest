// POST { targets?: { kcal, protein_g, water_ml } } -> { week_start, quests } (API.md "weekly-quests", D-100..D-102)
import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";
import { googlePlay, type Play } from "../_shared/play.ts";
import { askValidated, ProviderError, route } from "../_shared/ai.ts";
import { admin, authenticate, fail, json, readJson, refundQuota, takeQuota } from "../_shared/http.ts";
import { QUESTS_SYSTEM } from "../_shared/prompts.ts";
import {
  addDays, assignRewards, candidates, type DayTotal, type Pick, questsUserMessage, randomPicks, readTargets,
  validatePicks, weekStart,
} from "../_shared/quests.ts";

const COLUMNS = "slot, kind, target, last, why, reward, source, completed_on, created_at";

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
  if (!body) return fail(400, "bad_request", "Send a small JSON body.");
  let targets;
  try {
    targets = readTargets(body.targets);
  } catch {
    return fail(400, "bad_request", "Those targets look wrong.");
  }

  // The caller's own token: RLS and auth.uid() apply to every read (user_id filters too, belt and braces).
  const me = d.me(req);

  try {
    const { data: profile, error: pe } = await me.from("profiles").select("timezone, goal").eq("id", user.id).maybeSingle();
    if (pe) throw pe;
    if (!profile) return fail(400, "bad_request", "Set up your profile first.");
    const week = weekStart(new Date(), profile.timezone);

    const existing = await me.from("quests").select(COLUMNS).eq("user_id", user.id).eq("week_start", week).order("slot");
    if (existing.error) throw existing.error;
    if (existing.data.length) return json({ week_start: week, quests: existing.data });

    const [hist, badges, done] = await Promise.all([
      me.rpc("day_totals", { p_from: addDays(week, -28), p_to: addDays(week, -1) }),
      me.from("badges").select("badge").eq("user_id", user.id).like("badge", "q\\_%"),
      me.from("quests").select("kind").eq("user_id", user.id).eq("reward", "badge").not("completed_on", "is", null),
    ]);
    for (const r of [hist, badges, done]) if (r.error) throw r.error;
    const cands = candidates(hist.data as DayTotal[], targets);
    const earned = new Set<string>([
      ...(badges.data ?? []).map((b: { badge: string }) => b.badge.slice(2)),
      ...(done.data ?? []).map((q: { kind: string }) => q.kind),
    ]);

    let picks: Pick[] | null = null;
    try {
      const pool = await takeQuota(db, user, "quests", d.play);
      if (!(pool instanceof Response)) {
        try {
          const { value } = await d.ask(
            route("workout", false), QUESTS_SYSTEM,
            [{ type: "text", text: questsUserMessage(profile.goal, cands) }], 2048,
            (raw) => validatePicks(raw, cands),
          );
          picks = value;
        } catch (e) {
          console.error("quest AI failed", e instanceof Error ? e.message : e);
          if (e instanceof ProviderError) await refundQuota(db, user, "quests", pool);
        }
      }
    } catch (e) {
      console.error("quest quota failed", e instanceof Error ? e.message : e);
    }
    const source = picks ? "ai" : "rules";
    picks ??= randomPicks(cands, (n) => crypto.getRandomValues(new Uint32Array(1))[0] % n);

    const rows = assignRewards(picks, cands, earned, source).map(({ base: _base, ...r }) => ({
      ...r, user_id: user.id, week_start: week,
    }));
    // A second phone racing this one keeps the first complete set (all 3 slots conflict).
    const ins = await db.from("quests").upsert(rows, { onConflict: "user_id,week_start,slot", ignoreDuplicates: true });
    if (ins.error) console.error("quest insert failed", ins.error.code);

    const saved = await me.from("quests").select(COLUMNS).eq("user_id", user.id).eq("week_start", week).order("slot");
    if (saved.error) throw saved.error;
    if (!saved.data.length) throw new Error("no quests saved");
    return json({ week_start: week, quests: saved.data });
  } catch (e) {
    console.error("weekly-quests failed", e instanceof Error ? e.message : (e as { code?: string })?.code);
    return fail(500, "server_error", "Something went wrong. Please try again.");
  }
}
