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
Deno.test("workout: every heard exercise is kept; unreadable numbers become null", () => {
  const ok = validateWorkout({ title: "Push", entries: [
    { kind: "strength", exercise: "bench press", reps: 5, weight_kg: 80 },
    { kind: "cardio", exercise: "run", distance_km: 5, duration_s: null },
  ] });
  assertEquals(ok.entries.length, 2);
  assertEquals(ok.entries[0].reps, 5);
  // the user's failing case: no reps, unreadable reps, no weight, nothing at all
  const gaps = validateWorkout({ entries: [
    { kind: "strength", exercise: "calf raises", reps: null, weight_kg: 40 },
    { kind: "strength", exercise: "deadlift", reps: "fire haps", weight_kg: 100 },
    { kind: "strength", exercise: "lat pulldown", reps: 10 },
    { kind: "strength", exercise: "leg raise" },
    { kind: "cardio", exercise: "run" },
    { kind: "yoga", exercise: "sun salutation", reps: 0 },
  ] });
  assertEquals(gaps.entries.length, 6);
  // "sets" expands into one row per set, capped at 60 rows
  const sets = validateWorkout({ entries: [{ kind: "strength", exercise: "calf raise", sets: 3, reps: null, weight_kg: 40 }] });
  assertEquals(sets.entries.length, 3);
  assertEquals(validateWorkout({ entries: Array(5).fill({ kind: "strength", exercise: "x", sets: 20 }) }).entries.length, 60);
  assertEquals(gaps.entries[1].reps, null);
  assertEquals(gaps.entries[2].weight_kg, null);
  assertEquals(gaps.entries[4].distance_km, null);
  assertEquals(gaps.entries[5].kind, "strength");
  assertEquals(gaps.entries[5].reps, null);
  // rows with no name are dropped, not fatal
  assertEquals(validateWorkout({ entries: [{ kind: "strength", exercise: " " }, 7, null] }).entries.length, 0);
  assertThrows(() => validateWorkout({ nope: 1 }));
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

Deno.test("askValidated: refundable only when no attempt got a reply; input rejections are not retried", async () => {
  Deno.env.set("GEMINI_API_KEY", "test-key");
  const real = globalThis.fetch;
  const { askValidated, ProviderError, RejectedError, BadOutputError } = await import("./_shared/ai.ts");
  const reply = (text: string) =>
    new Response(JSON.stringify({ candidates: [{ content: { parts: [{ text }] } }] }));
  const run = async (responses: Response[]) => {
    let calls = 0;
    globalThis.fetch = (() => Promise.resolve(responses[calls++])) as typeof fetch;
    try {
      await askValidated({ provider: "gemini", model: "m" }, "s", [{ type: "text", text: "x" }], 10, (r) => r);
      return { calls, error: null as unknown };
    } catch (e) {
      return { calls, error: e };
    }
  };
  try {
    // bad output, then provider error: the model did answer once, so it is not refundable
    let r = await run([reply("garbage"), new Response("x", { status: 503 })]);
    assertEquals(r.error instanceof BadOutputError, true);
    // two provider failures: refundable
    r = await run([new Response("x", { status: 503 }), new Response("x", { status: 429 })]);
    assertEquals(r.error instanceof ProviderError, true);
    // input refused: stop at once, not refundable
    r = await run([new Response("x", { status: 400 }), reply("{}")]);
    assertEquals(r.calls, 1);
    assertEquals(r.error instanceof RejectedError, true);
  } finally {
    globalThis.fetch = real;
  }
});

Deno.test("route: text goes to OpenAI when its key is set, photos always to Gemini", async () => {
  const { route, askOpenAI, ProviderError, RejectedError } = await import("./_shared/ai.ts");
  Deno.env.delete("OPENAI_API_KEY");
  assertEquals(route("workout", false).provider, "gemini");
  Deno.env.set("OPENAI_API_KEY", "k");
  Deno.env.set("OPENAI_BASE_URL", "https://example.test/v1/chat/completions");
  const r = route("workout", false);
  assertEquals([r.provider, r.model], ["openai", "gpt-oss-20b"]);
  assertEquals(route("meal", true).provider, "gemini");
  const real = globalThis.fetch;
  let url = "", sent: Record<string, unknown> = {};
  globalThis.fetch = ((u: string, init: RequestInit) => {
    url = u;
    sent = JSON.parse(init.body as string);
    return Promise.resolve(new Response(JSON.stringify({ choices: [{ message: { content: "{}" } }] })));
  }) as typeof fetch;
  try {
    assertEquals(await askOpenAI("gpt-oss-20b", "sys", [{ type: "text", text: "hi" }], 100), "{}");
    assertEquals(url, "https://example.test/v1/chat/completions");
    assertEquals(sent.reasoning_effort, "low");
    const fail = async (status: number, body: string) => {
      globalThis.fetch = (() => Promise.resolve(new Response(body, { status }))) as typeof fetch;
      try { await askOpenAI("m", "s", [{ type: "text", text: "x" }], 10); } catch (e) { return e as Error; }
      throw new Error("expected a failure");
    };
    let err = await fail(404, '{"error":{"code":"model_not_found","message":"org_123 secret detail"}}');
    assertEquals(err instanceof ProviderError, true); // a config problem must refund the user's read
    assertEquals(err.message, "AI provider returned 404 (model_not_found)"); // no body text in logs
    err = await fail(400, "bad");
    assertEquals(err instanceof RejectedError, true); // the input was refused: no refund, no fallback
  } finally {
    globalThis.fetch = real;
    Deno.env.delete("OPENAI_API_KEY");
  }
});

Deno.test("fallback: OpenAI rate-limited or down goes to Gemini; both busy is a refundable RateLimitError", async () => {
  Deno.env.set("OPENAI_API_KEY", "k");
  Deno.env.set("OPENAI_BASE_URL", "https://o.test/v1");
  Deno.env.set("GEMINI_API_KEY", "g");
  const { askValidated, route, RateLimitError, ProviderError } = await import("./_shared/ai.ts");
  const real = globalThis.fetch;
  const gem = () => new Response(JSON.stringify({ candidates: [{ content: { parts: [{ text: "{}" }] } }] }));
  let calls: string[] = [];
  const serve = (o: Response, g: Response) => {
    calls = [];
    globalThis.fetch = ((u: string) => {
      const p = u.includes("o.test") ? "o" : "g";
      calls.push(p);
      return Promise.resolve(p === "o" ? o : g);
    }) as typeof fetch;
  };
  try {
    serve(new Response("x", { status: 429 }), gem());
    const r = await askValidated(route("workout", false), "s", [{ type: "text", text: "x" }], 10, (v) => v);
    assertEquals(r.used.provider, "gemini");
    serve(new Response("x", { status: 429 }), new Response("x", { status: 429 }));
    let err: unknown;
    try { await askValidated(route("workout", false), "s", [{ type: "text", text: "x" }], 10, (v) => v); } catch (e) { err = e; }
    assertEquals(err instanceof RateLimitError && err instanceof ProviderError, true);
    assertEquals(calls, ["o", "g"]); // no instant retry into the same limit
  } finally {
    globalThis.fetch = real;
    Deno.env.delete("OPENAI_API_KEY");
  }
});
