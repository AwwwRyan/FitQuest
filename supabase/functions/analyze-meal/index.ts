// POST { photo_path?: string, note?: string } -> { items, assumptions, ai: { provider, model, raw } }
import { askValidated, ProviderError, RateLimitError, route } from "../_shared/ai.ts";
import { admin, authenticate, fail, freeLeft, json, type Pool, readJson, refundQuota, takeQuota } from "../_shared/http.ts";
import { MEAL_SYSTEM } from "../_shared/prompts.ts";
import { validateMeal } from "../_shared/schemas.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";

const UUID = "[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}";
const PHOTO_PATH = new RegExp(`^${UUID}/${UUID}\\.jpg$`);

Deno.serve(async (req) => {
  if (req.method !== "POST") return fail(405, "bad_request", "POST only.");
  const db = admin();
  const user = await authenticate(req, db);
  if (user instanceof Response) return user;

  const body = await readJson(req);
  if (!body) return fail(400, "bad_request", "Send a small JSON body.");
  const note = typeof body.note === "string" ? body.note.trim() : "";
  const path = typeof body.photo_path === "string" ? body.photo_path : "";
  if (!note && !path) return fail(400, "bad_request", "Add a photo or a note.");
  if (note.length > 500) return fail(400, "bad_request", "Keep the note under 500 characters.");
  // The caller can only ever name a file in their own folder.
  if (path && !(PHOTO_PATH.test(path) && path.startsWith(`${user.id}/`))) {
    return fail(400, "bad_request", "That photo isn't available.");
  }

  const content: Parameters<typeof askValidated>[2] = [];
  if (path) {
    const { data, error } = await db.storage.from("meal-photos").download(path);
    if (error || !data) return fail(400, "bad_request", "That photo isn't available.");
    if (data.size > 5 * 1024 * 1024) return fail(400, "bad_request", "That photo is too large.");
    const bytes = new Uint8Array(await data.arrayBuffer());
    // Storage only checks the declared type; make sure it really is a JPEG before spending a unit.
    if (!(bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff)) {
      return fail(400, "bad_request", "That photo isn't a JPEG.");
    }
    content.push({ type: "image", data: encodeBase64(bytes) });
  }
  content.push({ type: "text", text: note ? `Note from the user: ${note}` : "No note. Estimate from the photo." });

  let pool: Pool | Response;
  try {
    pool = await takeQuota(db, user, "meal");
    if (pool instanceof Response) return pool;
  } catch (e) {
    console.error("quota failed", e instanceof Error ? e.message : e);
    return fail(500, "server_error", "Something went wrong. Please try again.");
  }

  const to = route("meal", path !== "");
  try {
    const { value, raw, used } = await askValidated(to, MEAL_SYSTEM, content, 4096, validateMeal);
    if (value.items.length === 0) {
      // No refund: junk input must not be free to retry.
      return fail(422, "no_food", "We couldn't find any food. Try another photo or describe the meal.");
    }
    return json({ ...value, ai: { provider: used.provider, model: used.model, raw }, ...freeLeft(pool) });
  } catch (e) {
    console.error("analyze-meal failed", e instanceof Error ? e.message : e);
    // Only a provider or network failure is not the user's doing; bad output still costs a unit.
    if (e instanceof ProviderError) await refundQuota(db, user, "meal", pool);
    if (e instanceof RateLimitError) {
      return fail(503, "busy", "Lots of people are logging right now. Try again in a minute.");
    }
    return fail(502, "ai_failed", "We couldn't analyse that meal. Your photo is saved; try again or enter it by hand.");
  }
});
