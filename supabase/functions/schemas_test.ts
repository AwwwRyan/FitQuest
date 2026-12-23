import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import { parseJsonObject } from "./_shared/ai.ts";
import { validateMeal, validateWorkout } from "./_shared/schemas.ts";

const item = { name: "Dal", quantity_description: "1 bowl", grams: 250, kcal: 220, protein_g: 12, carbs_g: 30, fat_g: 6, fiber_g: 8, confidence: "high" };

Deno.test("meal: accepts a good reply and defaults odd confidence", () => {
  const r = validateMeal({ items: [{ ...item, confidence: "sure" }], assumptions: ["a", 3] });
  assertEquals(r.items[0].confidence, "medium");
  assertEquals(r.assumptions, ["a"]);
});
Deno.test("meal: rejects negative, huge, missing or non-numeric values", () => {
  assertThrows(() => validateMeal({ items: [{ ...item, kcal: -1 }] }));
  assertThrows(() => validateMeal({ items: [{ ...item, kcal: 99999 }] }));
  assertThrows(() => validateMeal({ items: [{ ...item, grams: "250" }] }));
  assertThrows(() => validateMeal({ items: [{ ...item, name: " " }] }));
  assertThrows(() => validateMeal({ nope: 1 }));
});
Deno.test("workout: strength needs reps and weight, cardio needs distance or time", () => {
  const ok = validateWorkout({ title: "Push", entries: [
    { kind: "strength", exercise: "bench press", reps: 5, weight_kg: 80 },
    { kind: "cardio", exercise: "run", distance_km: 5, duration_s: null },
  ] });
  assertEquals(ok.entries.length, 2);
  assertThrows(() => validateWorkout({ entries: [{ kind: "strength", exercise: "squat", reps: 5 }] }));
  assertThrows(() => validateWorkout({ entries: [{ kind: "cardio", exercise: "run" }] }));
  assertThrows(() => validateWorkout({ entries: [{ kind: "yoga", exercise: "x" }] }));
});
Deno.test("parseJsonObject strips fences and chatter", () => {
  assertEquals(parseJsonObject('Sure!\n```json\n{"a":1}\n```'), { a: 1 });
  assertThrows(() => parseJsonObject("no json here"));
});

Deno.test("askGemini sends the key and image, and ignores thought parts", async () => {
  Deno.env.set("GEMINI_API_KEY", "test-key");
  const real = globalThis.fetch;
  let sent: { url: string; headers: Headers; body: Record<string, unknown> } | undefined;
  globalThis.fetch = ((url: string, init: RequestInit) => {
    sent = { url, headers: new Headers(init.headers), body: JSON.parse(init.body as string) };
    return Promise.resolve(new Response(JSON.stringify({
      candidates: [{ content: { parts: [{ text: "thinking", thought: true }, { text: '{"ok":' }, { text: "1}" }] } }],
    })));
  }) as typeof fetch;
  try {
    const { askGemini } = await import("./_shared/ai.ts");
    const out = await askGemini("m1", "sys", [{ type: "image", data: "QUJD" }, { type: "text", text: "hi" }], 100);
    assertEquals(out, '{"ok":1}');
    assertEquals(sent!.headers.get("x-goog-api-key"), "test-key");
    assertEquals(sent!.url.endsWith("/models/m1:generateContent"), true);
    // deno-lint-ignore no-explicit-any
    const parts = (sent!.body as any).contents[0].parts;
    assertEquals(parts[0].inline_data, { mime_type: "image/jpeg", data: "QUJD" });
    assertEquals(parts[1], { text: "hi" });
  } finally {
    globalThis.fetch = real;
  }
});

Deno.test("provider failures are ProviderError (refundable), bad output is not", async () => {
  Deno.env.set("GEMINI_API_KEY", "test-key");
  const real = globalThis.fetch;
  globalThis.fetch = (() => Promise.resolve(new Response("nope", { status: 503 }))) as typeof fetch;
  try {
    const { askGemini, ProviderError, parseJsonObject } = await import("./_shared/ai.ts");
    try {
      await askGemini("m", "s", [{ type: "text", text: "x" }], 10);
      throw new Error("should have thrown");
    } catch (e) {
      assertEquals(e instanceof ProviderError, true);
    }
    try {
      parseJsonObject("garbage");
    } catch (e) {
      assertEquals(e instanceof ProviderError, false);
    }
  } finally {
    globalThis.fetch = real;
  }
});
