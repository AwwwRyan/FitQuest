// Handler tests with fake clients and a fake AI: quota, refunds, reuse and refusals (TESTING.md Phase 6/7).
import { assertEquals } from "jsr:@std/assert@1";
import { ProviderError, RateLimitError } from "./_shared/ai.ts";
import { dayRows, fakeClient, type Op, post } from "./fake_supabase.ts";
import { handle as summary } from "./progress-summary/handler.ts";
import { handle as quests } from "./weekly-quests/handler.ts";

const profile = { timezone: "UTC", goal: "maintain" };
Deno.env.set("FREE_TRIES_KEY", "test-key");
const future = new Date(Date.now() + 86_400_000).toISOString();
/** A developer grant row (Pro) or none (free). */
const ents = (pro: boolean) => pro ? [{ source: "grant", purchase_token: null, expires_at: future, checked_at: new Date().toISOString() }] : [];
const noPlay = {
  get: () => Promise.reject(new Error("no play in tests")),
  acknowledge: () => Promise.resolve(),
  cancel: () => Promise.resolve(),
};
const used = { provider: "openai" as const, model: "m" };

/** progress-summary against a fake database that remembers the saved summary. */
function summaryWorld(opts: { logged?: boolean; quota?: boolean; pro?: boolean; free?: boolean; ask?: () => unknown } = {}) {
  const log: string[] = [];
  let saved: Record<string, unknown> | null = null;
  let asks = 0;
  const resolve = (table: string, ops: Op[]) => {
    if (table === "profiles") return profile;
    if (table === "entitlements") return ents(opts.pro ?? true);
    if (table === "weight_entries") return [];
    if (table === "summaries") {
      const up = ops.find((o) => o.m === "upsert");
      if (up) saved = up.a[0] as Record<string, unknown>;
      return saved;
    }
    throw new Error(`unexpected table ${table}`);
  };
  const rpc = {
    day_totals: (a: Record<string, unknown>) => dayRows(a, opts.logged ?? true),
    take_ai_quota: () => opts.quota ?? true,
    refund_ai_quota: () => null,
    take_free_quota: () => (opts.free ?? true ? 0 : -1),
    refund_free_quota: () => null,
  };
  const client = fakeClient(resolve, rpc, log);
  const deps = {
    db: () => client,
    me: () => client,
    play: noPlay,
    ask: (() => {
      asks++;
      if (opts.ask) return opts.ask();
      return Promise.resolve({ value: ["One.", "Two.", "Three."], raw: "", used });
    }) as never,
  };
  return { log, deps, asks: () => asks };
}

Deno.test("summary: second tap with the same numbers reuses the saved summary, no quota, no AI", async () => {
  const w = summaryWorld();
  const first = await summary(post({ range: "week" }), w.deps);
  assertEquals(first.status, 200);
  assertEquals((await first.json()).insights, ["One.", "Two.", "Three."]);
  const second = await summary(post({ range: "week" }), w.deps);
  assertEquals(second.status, 200);
  assertEquals((await second.json()).insights, ["One.", "Two.", "Three."]);
  assertEquals(w.asks(), 1);
  assertEquals(w.log.filter((l) => l === "rpc.take_ai_quota").length, 1);
});

Deno.test("summary: nothing logged is refused before any quota or AI", async () => {
  const w = summaryWorld({ logged: false });
  const r = await summary(post({ range: "month" }), w.deps);
  assertEquals(r.status, 400);
  assertEquals((await r.json()).error.code, "nothing_logged");
  assertEquals(w.log.includes("rpc.take_ai_quota"), false);
  assertEquals(w.asks(), 0);
});

Deno.test("summary: provider failure refunds (502); rate limit refunds (503); no quota left is 429 without AI", async () => {
  const down = summaryWorld({ ask: () => Promise.reject(new ProviderError("down")) });
  assertEquals((await summary(post({ range: "week" }), down.deps)).status, 502);
  assertEquals(down.log.includes("rpc.refund_ai_quota"), true);

  const busy = summaryWorld({ ask: () => Promise.reject(new RateLimitError("busy")) });
  assertEquals((await summary(post({ range: "week" }), busy.deps)).status, 503);
  assertEquals(busy.log.includes("rpc.refund_ai_quota"), true);

  const empty = summaryWorld({ quota: false });
  assertEquals((await summary(post({ range: "week" }), empty.deps)).status, 429);
  assertEquals(empty.asks(), 0);
});

Deno.test("summary: bad output costs the unit (no refund)", async () => {
  const w = summaryWorld({ ask: () => Promise.reject(new Error("bad output")) });
  assertEquals((await summary(post({ range: "week" }), w.deps)).status, 502);
  assertEquals(w.log.includes("rpc.refund_ai_quota"), false);
});

/** weekly-quests against a fake database that remembers inserted quests. */
function questWorld(opts: { existing?: boolean; pro?: boolean; ask?: () => unknown } = {}) {
  const log: string[] = [];
  let rows: Record<string, unknown>[] = opts.existing ? [{ slot: 1, kind: "log" }] : [];
  let asks = 0;
  const resolve = (table: string, ops: Op[]) => {
    if (table === "profiles") return profile;
    if (table === "entitlements") return ents(opts.pro ?? true);
    if (table === "badges") return [];
    if (table === "quests") {
      const up = ops.find((o) => o.m === "upsert");
      if (up) rows = up.a[0] as Record<string, unknown>[];
      return ops.some((o) => o.m === "not") ? [] : rows; // "not" = the completed-quests query
    }
    throw new Error(`unexpected table ${table}`);
  };
  const rpc = {
    day_totals: (a: Record<string, unknown>) => dayRows(a, false),
    take_ai_quota: () => true,
    refund_ai_quota: () => null,
    take_free_quota: (a: Record<string, unknown>) => ((a.p_limit as number) > 0 ? 0 : -1),
  };
  const client = fakeClient(resolve, rpc, log);
  const deps = {
    db: () => client,
    me: () => client,
    play: noPlay,
    ask: (() => {
      asks++;
      return opts.ask ? opts.ask() : Promise.reject(new Error("unused"));
    }) as never,
  };
  return { log, deps, asks: () => asks, rows: () => rows };
}

Deno.test("quests: an existing week is returned without quota or AI", async () => {
  const w = questWorld({ existing: true });
  const r = await quests(post({}), w.deps);
  assertEquals(r.status, 200);
  assertEquals(w.log.includes("rpc.take_ai_quota"), false);
  assertEquals(w.asks(), 0);
});

Deno.test("quests: provider down refunds and still gives 3 rule-picked quests", async () => {
  const w = questWorld({ ask: () => Promise.reject(new ProviderError("down")) });
  const r = await quests(post({}), w.deps);
  assertEquals(r.status, 200);
  assertEquals(w.log.includes("rpc.refund_ai_quota"), true);
  assertEquals(w.rows().length, 3);
  assertEquals(w.rows().every((q) => q.source === "rules"), true);
});

Deno.test("quests: invalid targets are refused before any work", async () => {
  const w = questWorld();
  const r = await quests(post({ targets: { kcal: 5, protein_g: 1, water_ml: 1 } }), w.deps);
  assertEquals(r.status, 400);
  assertEquals(w.log.length, 0);
});

Deno.test("free user: summary uses a free try; none left is 402 pro_required without AI", async () => {
  const ok = summaryWorld({ pro: false });
  assertEquals((await summary(post({ range: "week" }), ok.deps)).status, 200);
  assertEquals(ok.log.includes("rpc.take_free_quota"), true);
  assertEquals(ok.log.includes("rpc.take_ai_quota"), false);

  const down = summaryWorld({ pro: false, ask: () => Promise.reject(new ProviderError("down")) });
  assertEquals((await summary(post({ range: "week" }), down.deps)).status, 502);
  assertEquals(down.log.includes("rpc.refund_free_quota"), true);

  const out = summaryWorld({ pro: false, free: false });
  const r = await summary(post({ range: "week" }), out.deps);
  assertEquals(r.status, 402);
  assertEquals((await r.json()).error.code, "pro_required");
  assertEquals(out.asks(), 0);
});

Deno.test("free user: weekly quests never call the AI and still get 3 rule quests", async () => {
  const w = questWorld({ pro: false, ask: () => Promise.reject(new Error("must not be called")) });
  assertEquals((await quests(post({}), w.deps)).status, 200);
  assertEquals(w.asks(), 0);
  assertEquals(w.rows().length, 3);
  assertEquals(w.rows().every((q) => q.source === "rules"), true);
});
