// POST { text: string } -> { title, entries, ai: { provider, model } }
import { askValidated, ProviderError, RateLimitError, route } from "../_shared/ai.ts";
import { admin, authenticate, fail, freeLeft, json, type Pool, readJson, refundQuota, takeQuota } from "../_shared/http.ts";
import { WORKOUT_SYSTEM } from "../_shared/prompts.ts";
import { validateWorkout } from "../_shared/schemas.ts";

Deno.serve(async (req) => {
  if (req.method !== "POST") return fail(405, "bad_request", "POST only.");
  const db = admin();
  const user = await authenticate(req, db);
  if (user instanceof Response) return user;

  const body = await readJson(req);
  if (!body) return fail(400, "bad_request", "Send a small JSON body.");
  const text = typeof body.text === "string" ? body.text.trim() : "";
  if (!text) return fail(400, "bad_request", "Describe your workout first.");
  if (text.length > 2000) return fail(400, "bad_request", "Keep it under 2000 characters.");

  let pool: Pool | Response;
  try {
    pool = await takeQuota(db, user, "workout");
    if (pool instanceof Response) return pool;
  } catch (e) {
    console.error("quota failed", e instanceof Error ? e.message : e);
    return fail(500, "server_error", "Something went wrong. Please try again.");
  }

  const to = route("workout", false);
  try {
    const { value, used } = await askValidated(
      to, WORKOUT_SYSTEM, [{ type: "text", text: `Workout description:\n${text}` }], 4096, validateWorkout,
    );
    if (value.entries.length === 0) {
      // No refund: junk input must not be free to retry.
      return fail(422, "no_workout", "That doesn't look like a workout. Try listing exercises, sets and reps.");
    }
    return json({ ...value, ai: { provider: used.provider, model: used.model }, ...freeLeft(pool) });
  } catch (e) {
    console.error("parse-workout failed", e instanceof Error ? e.message : e);
    // Only a provider or network failure is not the user's doing; bad output still costs a unit.
    if (e instanceof ProviderError) await refundQuota(db, user, "workout", pool);
    if (e instanceof RateLimitError) {
      return fail(503, "busy", "Lots of people are logging right now. Try again in a minute.");
    }
    return fail(502, "ai_failed", "We couldn't read that workout. Try again or add it by hand.");
  }
});
