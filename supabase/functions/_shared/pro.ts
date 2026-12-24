// Who has QuestFit Pro (D-116, D-117), and whose free tries a call uses.
import type { SupabaseClient, User } from "npm:@supabase/supabase-js@2";
import { GoneError, googlePlay, type Play, readSub } from "./play.ts";

type Row = { source: string; purchase_token: string | null; expires_at: string; checked_at: string };

const HOUR = 3_600_000;

/**
 * True while a grant or a Play subscription is active. A Play row is re-checked with Google when it
 * was last confirmed over 24 h ago, or (at most every 10 min) once its expiry has passed, so renewals
 * carry on and refunds or lapses end within a day without real-time notifications. A Google outage
 * never takes Pro away: the stored expiry stands.
 */
export async function isPro(db: SupabaseClient, userId: string, play: Play = googlePlay, now = Date.now()) {
  const { data, error } = await db.from("entitlements")
    .select("source, purchase_token, expires_at, checked_at").eq("user_id", userId);
  if (error) throw error;
  let pro = false;
  for (const r of (data ?? []) as Row[]) {
    const live = Date.parse(r.expires_at) > now;
    const age = now - Date.parse(r.checked_at);
    if (r.source !== "play" || !r.purchase_token || !(age > 24 * HOUR || (!live && age > HOUR / 6))) {
      pro ||= live;
      continue;
    }
    try {
      const s = readSub(await play.get(r.purchase_token), now);
      const expires = s?.expiresAt ?? new Date(now).toISOString();
      await db.from("entitlements").update({
        expires_at: expires,
        auto_renewing: s?.autoRenewing ?? false,
        base_plan: s?.basePlan ?? null,
        checked_at: new Date(now).toISOString(),
      }).eq("user_id", userId).eq("source", "play");
      pro ||= s?.active ?? false;
    } catch (e) {
      if (e instanceof GoneError) {
        await db.from("entitlements").update({ expires_at: new Date(now).toISOString(), checked_at: new Date(now).toISOString() })
          .eq("user_id", userId).eq("source", "play");
      } else {
        console.error("play re-check failed", e instanceof Error ? e.message : e);
        pro ||= live;
      }
    }
  }
  return pro;
}

/**
 * Free tries are counted per Google account, as an HMAC with the FREE_TRIES_KEY secret, so they
 * survive account deletion without storing anything that names the person (D-117). Null without a
 * Google identity: the app only signs in with Google, and a user-id key would reset on every new
 * account made through the Auth API (D-121).
 */
export async function freeSubject(user: User): Promise<string | null> {
  const secret = Deno.env.get("FREE_TRIES_KEY");
  if (!secret) throw new Error("FREE_TRIES_KEY is not set");
  const google = user.identities?.find((i) => i.provider === "google");
  if (!google) return null;
  const id = `google:${google.id}`;
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const mac = new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(id)));
  return [...mac].map((b) => b.toString(16).padStart(2, "0")).join("");
}
