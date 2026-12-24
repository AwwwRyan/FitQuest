// POST { purchase_token } -> { pro, expires_at } (API.md "verify-purchase", D-116, D-117).
// Trusts only Google's answer: product, plan, expiry and owner come from the Play Developer API.
import type { SupabaseClient } from "npm:@supabase/supabase-js@2";
import { admin, authenticate, fail, json, readJson } from "../_shared/http.ts";
import { GoneError, googlePlay, type Play, readSub } from "../_shared/play.ts";

export const deps = { db: (): SupabaseClient => admin(), play: googlePlay as Play };

const other = () => fail(409, "other_account", "This subscription belongs to another QuestFit account.");

export async function handle(req: Request, d = deps): Promise<Response> {
  if (req.method !== "POST") return fail(405, "bad_request", "POST only.");
  const db = d.db();
  const user = await authenticate(req, db);
  if (user instanceof Response) return user;
  const body = await readJson(req);
  const token = body?.purchase_token;
  if (typeof token !== "string" || token.length < 10 || token.length > 512) {
    return fail(400, "bad_request", "Missing purchase.");
  }

  let sub;
  try {
    sub = readSub(await d.play.get(token));
  } catch (e) {
    if (e instanceof GoneError) return fail(400, "bad_purchase", "This purchase has ended.");
    console.error("verify-purchase: play failed", e instanceof Error ? e.message : e);
    return fail(503, "busy", "We couldn't reach Google Play. Your purchase is safe; we'll try again.");
  }
  if (!sub) return fail(400, "bad_purchase", "That isn't a QuestFit Pro purchase.");

  try {
    // Ownership: the account id set at purchase, else (resubscribed in the Play Store) the owner of
    // the token it replaced. A token already stored for someone else is never moved.
    const mine = async (t: string) => {
      const { data, error } = await db.from("entitlements").select("user_id").eq("purchase_token", t).maybeSingle();
      if (error) throw error;
      return data?.user_id as string | undefined;
    };
    const stored = await mine(token);
    if (stored && stored !== user.id) return other();
    if (sub.owner ? sub.owner !== user.id : !stored && (!sub.linked || (await mine(sub.linked)) !== user.id)) {
      return other();
    }

    const { error } = await db.from("entitlements").upsert({
      user_id: user.id,
      source: "play",
      purchase_token: token,
      base_plan: sub.basePlan,
      expires_at: sub.expiresAt,
      auto_renewing: sub.autoRenewing,
      checked_at: new Date().toISOString(),
    }, { onConflict: "user_id,source" });
    if (error) throw error;
  } catch (e) {
    console.error("verify-purchase: db failed", e instanceof Error ? e.message : (e as { code?: string })?.code);
    return fail(503, "busy", "We couldn't save your purchase yet. It's safe; we'll try again.");
  }

  // Saved first, then acknowledged; the app's completePurchase also acknowledges, so this is best effort.
  if (sub.needsAck) {
    await d.play.acknowledge(token).catch((e) => console.error("acknowledge failed", e instanceof Error ? e.message : e));
  }
  return json({ pro: sub.active, expires_at: sub.expiresAt });
}
