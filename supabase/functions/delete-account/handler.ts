// POST {} -> 204. Cancels a QuestFit Pro renewal in Google Play, deletes the caller's meal photos and
// avatar, then their auth user (rows cascade). Free-try counts stay: they name no one (D-117).
import type { SupabaseClient } from "npm:@supabase/supabase-js@2";
import { admin, authenticate, fail } from "../_shared/http.ts";
import { GoneError, googlePlay, type Play } from "../_shared/play.ts";

export const deps = { db: (): SupabaseClient => admin(), play: googlePlay as Play };

const BUCKETS = ["meal-photos", "avatars"];

async function sweepBucket(db: SupabaseClient, name: string, uid: string) {
  const bucket = db.storage.from(name);
  for (let pass = 0; pass < 20; pass++) {
    const { data, error } = await bucket.list(uid, { limit: 1000 });
    if (error) throw error;
    if (!data?.length) return;
    const { error: rmError } = await bucket.remove(data.map((f) => `${uid}/${f.name}`));
    if (rmError) throw rmError;
  }
  throw new Error(`${name} did not clear`);
}

async function sweepPhotos(db: SupabaseClient, uid: string) {
  for (const name of BUCKETS) await sweepBucket(db, name, uid);
}

export async function handle(req: Request, d = deps): Promise<Response> {
  if (req.method !== "POST") return fail(405, "bad_request", "POST only.");
  const db = d.db();
  const user = await authenticate(req, db);
  if (user instanceof Response) return user;

  // A deleted account can't use Pro, so its renewal must stop first (D-117). If Google can't be
  // reached, stop here so the user isn't billed for an account that no longer exists. Cancelled
  // whatever the stored auto_renewing says: it can be a day old, and a sub on hold can still recover.
  try {
    const { data, error } = await db.from("entitlements").select("purchase_token")
      .eq("user_id", user.id).eq("source", "play").maybeSingle();
    if (error) throw error;
    if (data?.purchase_token) {
      await d.play.cancel(data.purchase_token).catch((e) => {
        if (!(e instanceof GoneError)) throw e;
      });
    }
  } catch (e) {
    console.error("delete-account: cancel failed", e instanceof Error ? e.message : e);
    return fail(409, "cancel_failed", "We couldn't cancel your QuestFit Pro renewal. Cancel it in Google Play, then delete again.");
  }

  try {
    // Photos go first and again after the user row is gone, so an upload racing the delete
    // can't leave files behind. Capped passes: a bucket that won't empty must not hang us.
    await sweepPhotos(db, user.id);
    const { error } = await db.auth.admin.deleteUser(user.id);
    if (error) throw error;
    await sweepPhotos(db, user.id).catch((e) => console.error("late sweep failed", e));
    return new Response(null, { status: 204 });
  } catch (e) {
    console.error("delete-account failed", e instanceof Error ? e.message : e);
    return fail(500, "delete_failed", "We couldn't delete your account. Please try again.");
  }
}
