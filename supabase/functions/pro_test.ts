// QuestFit Pro (D-117): reading Play subscriptions, the Pro re-check and purchase ownership.
import { assertEquals } from "jsr:@std/assert@1";
import { fakeClient, type Op, post } from "./fake_supabase.ts";
import { GoneError, type PlaySub, readSub } from "./_shared/play.ts";
import { isPro } from "./_shared/pro.ts";
import { freeLeft, takeQuota } from "./_shared/http.ts";
import { handle as verify } from "./verify-purchase/handler.ts";
import { handle as deleteAccount } from "./delete-account/handler.ts";

const NOW = Date.parse("2026-12-24T12:00:00Z");
const iso = (ms: number) => new Date(ms).toISOString();
const DAY = 86_400_000;

const sub = (o: Partial<PlaySub> = {}, expiry = NOW + 30 * DAY): PlaySub => ({
  subscriptionState: "SUBSCRIPTION_STATE_ACTIVE",
  acknowledgementState: "ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED",
  externalAccountIdentifiers: { obfuscatedExternalAccountId: "u1" },
  lineItems: [{ productId: "questfit_pro", expiryTime: iso(expiry), autoRenewingPlan: { autoRenewEnabled: true }, offerDetails: { basePlanId: "monthly" } }],
  ...o,
});

Deno.test("readSub: active, grace and canceled-before-expiry count; hold, pending and past expiry don't", () => {
  assertEquals(readSub(sub(), NOW)?.active, true);
  assertEquals(readSub(sub({ subscriptionState: "SUBSCRIPTION_STATE_IN_GRACE_PERIOD" }), NOW)?.active, true);
  assertEquals(readSub(sub({ subscriptionState: "SUBSCRIPTION_STATE_CANCELED" }), NOW)?.active, true);
  for (const s of ["SUBSCRIPTION_STATE_ON_HOLD", "SUBSCRIPTION_STATE_PENDING", "SUBSCRIPTION_STATE_PAUSED", "SUBSCRIPTION_STATE_EXPIRED"]) {
    const r = readSub(sub({ subscriptionState: s }), NOW)!;
    assertEquals([r.active, r.expiresAt], [false, iso(NOW)], s);
  }
  assertEquals(readSub(sub({}, NOW - DAY), NOW)?.active, false);
  assertEquals(readSub(sub({ lineItems: [{ productId: "other", expiryTime: iso(NOW + DAY) }] }), NOW), null);
  assertEquals(readSub(sub({ acknowledgementState: "ACKNOWLEDGEMENT_STATE_PENDING" }), NOW)?.needsAck, true);
});

function world(rows: Record<string, unknown>[], play: Partial<{ get: () => Promise<PlaySub> }> = {}) {
  const log: string[] = [];
  const updates: Record<string, unknown>[] = [];
  let gets = 0;
  const resolve = (table: string, ops: Op[]) => {
    if (table !== "entitlements") throw new Error(table);
    const up = ops.find((o) => o.m === "update" || o.m === "upsert");
    if (up) updates.push(up.a[0] as Record<string, unknown>);
    const eq = ops.find((o) => o.m === "eq" && o.a[0] === "purchase_token");
    if (eq) return rows.find((r) => r.purchase_token === eq.a[1]) ?? null;
    return rows;
  };
  const db = fakeClient(resolve, {}, log);
  const p = {
    get: () => {
      gets++;
      return play.get ? play.get() : Promise.resolve(sub());
    },
    acknowledge: () => Promise.resolve(),
    cancel: () => Promise.resolve(),
  };
  return { db, play: p, updates, gets: () => gets };
}

Deno.test("isPro: fresh rows need no Google call; a stale play row is re-checked; outages keep Pro", async () => {
  const fresh = world([{ source: "play", purchase_token: "t", expires_at: iso(NOW + DAY), checked_at: iso(NOW - 60_000) }]);
  assertEquals(await isPro(fresh.db, "u1", fresh.play, NOW), true);
  assertEquals(fresh.gets(), 0);

  const refunded = world(
    [{ source: "play", purchase_token: "t", expires_at: iso(NOW + 300 * DAY), checked_at: iso(NOW - 2 * DAY) }],
    { get: () => Promise.resolve(sub({ subscriptionState: "SUBSCRIPTION_STATE_EXPIRED" })) },
  );
  assertEquals(await isPro(refunded.db, "u1", refunded.play, NOW), false);
  assertEquals(refunded.updates[0].expires_at, iso(NOW));

  const renewed = world([{ source: "play", purchase_token: "t", expires_at: iso(NOW - 60_000), checked_at: iso(NOW - DAY / 2) }]);
  assertEquals(await isPro(renewed.db, "u1", renewed.play, NOW), true);

  const gone = world(
    [{ source: "play", purchase_token: "t", expires_at: iso(NOW + DAY), checked_at: iso(NOW - 2 * DAY) }],
    { get: () => Promise.reject(new GoneError("410")) },
  );
  assertEquals(await isPro(gone.db, "u1", gone.play, NOW), false);

  const outage = world(
    [{ source: "play", purchase_token: "t", expires_at: iso(NOW + DAY), checked_at: iso(NOW - 2 * DAY) }],
    { get: () => Promise.reject(new Error("500")) },
  );
  assertEquals(await isPro(outage.db, "u1", outage.play, NOW), true);

  const grant = world([{ source: "grant", purchase_token: null, expires_at: iso(NOW + DAY), checked_at: iso(NOW - 9 * DAY) }]);
  assertEquals(await isPro(grant.db, "u1", grant.play, NOW), true);
  assertEquals(grant.gets(), 0);
});

const call = (w: ReturnType<typeof world>, token = "token-123456") =>
  verify(post({ purchase_token: token }), { db: () => w.db, play: w.play });

Deno.test("verify-purchase: the buyer gets Pro; another account's purchase is refused and never moved", async () => {
  const mine = world([]);
  const r = await call(mine);
  assertEquals(r.status, 200);
  assertEquals((await r.json()).pro, true);
  assertEquals(mine.updates[0].user_id, "u1");
  assertEquals(mine.updates[0].base_plan, "monthly");

  const theirs = world([], { get: () => Promise.resolve(sub({ externalAccountIdentifiers: { obfuscatedExternalAccountId: "u2" } })) });
  assertEquals((await call(theirs)).status, 409);
  assertEquals(theirs.updates.length, 0);

  const stored = world([{ user_id: "u2", purchase_token: "token-123456" }]);
  assertEquals((await call(stored)).status, 409);
  assertEquals(stored.updates.length, 0);
});

Deno.test("verify-purchase: resubscribed in the Play Store (no account id) is matched by the replaced token", async () => {
  const noId = { externalAccountIdentifiers: {}, linkedPurchaseToken: "old-token-1" };
  const ok = world([{ user_id: "u1", purchase_token: "old-token-1" }], { get: () => Promise.resolve(sub(noId)) });
  assertEquals((await call(ok)).status, 200);
  const stranger = world([], { get: () => Promise.resolve(sub(noId)) });
  assertEquals((await call(stranger)).status, 409);
});

Deno.test("verify-purchase: Google down is a retryable 503 and writes nothing", async () => {
  const w = world([], { get: () => Promise.reject(new Error("500")) });
  assertEquals((await call(w)).status, 503);
  assertEquals(w.updates.length, 0);
});

Deno.test("takeQuota: a free user gets the tries left; none left, or no Google identity, is 402 pro_required", async () => {
  Deno.env.set("FREE_TRIES_KEY", "k".repeat(64));
  type U = import("npm:@supabase/supabase-js@2").User;
  const user = { id: "u1", identities: [{ provider: "google", id: "g1" }] } as unknown as U;
  const log: string[] = [];
  const free = (left: number) => fakeClient(() => [], { take_free_quota: () => left }, log);
  const pool = await takeQuota(free(2), user, "meal");
  assertEquals(pool instanceof Response ? null : freeLeft(pool), { free_left: 2 });
  const none = await takeQuota(free(-1), user, "meal");
  assertEquals(none instanceof Response ? none.status : null, 402);

  // An email account made through the Auth API would get fresh tries per account: no free tries at all.
  log.length = 0;
  const noGoogle = await takeQuota(free(2), { id: "u9", identities: [{ provider: "email", id: "e1" }] } as unknown as U, "meal");
  assertEquals(noGoogle instanceof Response ? noGoogle.status : null, 402);
  assertEquals(log.includes("rpc.take_free_quota"), false);
});

/** delete-account against a fake: the stored play row, a recorded cancel, deleteUser and empty buckets. */
function deletion(token: string | null, cancel: () => Promise<void> = () => Promise.resolve()) {
  const log: string[] = [];
  const db = fakeClient(() => (token ? { purchase_token: token } : null), {}, log) as unknown as Record<string, unknown>;
  db.storage = { from: () => ({ list: () => Promise.resolve({ data: [], error: null }), remove: () => Promise.resolve({ error: null }) }) };
  db.auth = {
    getUser: () => Promise.resolve({ data: { user: { id: "u1" } }, error: null }),
    admin: { deleteUser: () => (log.push("deleteUser"), Promise.resolve({ error: null })) },
  };
  const play = { get: () => Promise.resolve(sub()), acknowledge: () => Promise.resolve(), cancel: () => (log.push("cancel"), cancel()) };
  const run = () => deleteAccount(post({}), { db: () => db as never, play });
  return { log, run };
}

Deno.test("delete-account: any Play token is cancelled first; gone is fine; Google down stops the delete (409)", async () => {
  const renewing = deletion("token-123456");
  assertEquals((await renewing.run()).status, 204);
  assertEquals(renewing.log, ["cancel", "deleteUser"]);

  const gone = deletion("token-123456", () => Promise.reject(new GoneError("410")));
  assertEquals((await gone.run()).status, 204);

  const down = deletion("token-123456", () => Promise.reject(new Error("500")));
  assertEquals((await down.run()).status, 409);
  assertEquals(down.log, ["cancel"]);

  const free = deletion(null);
  assertEquals((await free.run()).status, 204);
  assertEquals(free.log, ["deleteUser"]);
});
