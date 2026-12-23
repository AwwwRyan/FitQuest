// POST {} -> 204. Deletes the caller's meal photos and avatar, then their auth user (rows cascade).
import { admin, authenticate, fail } from "../_shared/http.ts";

const BUCKETS = ["meal-photos", "avatars"];

async function sweepBucket(db: ReturnType<typeof admin>, name: string, uid: string) {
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

async function sweepPhotos(db: ReturnType<typeof admin>, uid: string) {
  for (const name of BUCKETS) await sweepBucket(db, name, uid);
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return fail(405, "bad_request", "POST only.");
  const db = admin();
  const user = await authenticate(req, db);
  if (user instanceof Response) return user;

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
});
