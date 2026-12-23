// The only place that talks to an AI provider. Keys and models come from function secrets (D-018).
// Text goes to an OpenAI-compatible API when OPENAI_API_KEY is set; photos (and everything without that key) go to Gemini (D-081).
export type Block = { type: "text"; text: string } | { type: "image"; data: string }; // image = base64 JPEG

/** The provider or network failed (not the user's input): the only case where a quota unit is refunded. */
export class ProviderError extends Error {}
/** The provider's rate limit (429). Refundable; not retried on the same provider, which would only hit the limit again (D-084). */
export class RateLimitError extends ProviderError {}
/** The provider rejected the input (bad image, too large): the user's doing, so no refund and no retry. */
export class RejectedError extends Error {}
/** The model answered, but not in a usable shape. Costs a unit even if a later attempt hit a provider error. */
export class BadOutputError extends Error {}

export const MEAL_MODEL = () => Deno.env.get("MEAL_MODEL") ?? "gemini-3-flash-preview";
export const WORKOUT_MODEL = () => Deno.env.get("WORKOUT_MODEL") ?? "gemini-3.1-flash-lite";

export type Route = { provider: "openai" | "gemini"; model: string; fallback?: Route };

/** Which provider and model answer this request. gpt-oss reads text only, so a photo always goes to Gemini.
 *  Text on OpenAI falls back to Gemini when OpenAI is rate-limited or down (D-084); photos have no second provider. */
export function route(task: "meal" | "workout", hasImage: boolean): Route {
  const gemini: Route = { provider: "gemini", model: task === "meal" ? MEAL_MODEL() : WORKOUT_MODEL() };
  if (Deno.env.get("OPENAI_API_KEY") && !hasImage) {
    const model = Deno.env.get(task === "meal" ? "OPENAI_MEAL_MODEL" : "OPENAI_WORKOUT_MODEL") ?? "gpt-oss-20b";
    return { provider: "openai", model, fallback: Deno.env.get("GEMINI_API_KEY") ? gemini : undefined };
  }
  return gemini;
}

/** OpenAI-compatible chat completions (text only). Every failure is the provider's: our text input is already capped. */
export async function askOpenAI(model: string, system: string, content: Block[], maxTokens: number) {
  const key = Deno.env.get("OPENAI_API_KEY");
  if (!key) throw new Error("OPENAI_API_KEY is not set");
  const base = (Deno.env.get("OPENAI_BASE_URL") ?? "https://api.openai.com/v1").replace(/\/+$/, "").replace(/\/chat\/completions$/, "");
  const res = await fetch(`${base}/chat/completions`, {
    method: "POST",
    headers: { authorization: `Bearer ${key}`, "content-type": "application/json" },
    body: JSON.stringify({
      model,
      messages: [
        { role: "system", content: system },
        { role: "user", content: content.filter((b) => b.type === "text").map((b) => (b as { text: string }).text).join("\n") },
      ],
      reasoning_effort: "low", // gpt-oss: least thinking, lowest latency and cost
      max_completion_tokens: maxTokens,
    }),
    signal: AbortSignal.timeout(45_000),
  }).catch((e) => {
    throw new ProviderError(`AI request failed: ${e instanceof Error ? e.message : e}`);
  });
  if (!res.ok) {
    // Same blame split as Gemini; 404 = wrong model name (our config). Only the status and the provider's
    // short error code are logged: the body can carry account ids or echo the user's text.
    const code = await res.json().then((b) => b?.error?.code, () => undefined);
    const msg = `AI provider returned ${res.status}${typeof code === "string" ? ` (${code.slice(0, 40)})` : ""}`;
    const ours = res.status === 429 || res.status >= 500 || [401, 403, 404].includes(res.status);
    throw new (res.status === 429 ? RateLimitError : ours ? ProviderError : RejectedError)(msg);
  }
  const body = await res.json();
  const text = body.choices?.[0]?.message?.content;
  if (typeof text !== "string" || !text) throw new Error("AI reply had no text");
  return text;
}

export async function askGemini(model: string, system: string, content: Block[], maxTokens: number) {
  const key = Deno.env.get("GEMINI_API_KEY");
  if (!key) throw new Error("GEMINI_API_KEY is not set");
  const res = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, {
    method: "POST",
    headers: { "x-goog-api-key": key, "content-type": "application/json" },
    body: JSON.stringify({
      system_instruction: { parts: [{ text: system }] },
      contents: [{
        role: "user",
        parts: content.map((b) =>
          b.type === "text" ? { text: b.text } : { inline_data: { mime_type: "image/jpeg", data: b.data } }
        ),
      }],
      // Thinking tokens count against the limit, so leave room beyond the JSON itself.
      generationConfig: { responseMimeType: "application/json", maxOutputTokens: maxTokens },
    }),
    signal: AbortSignal.timeout(45_000),
  }).catch((e) => {
    throw new ProviderError(`AI request failed: ${e instanceof Error ? e.message : e}`);
  });
  if (!res.ok) {
    // 429, 5xx and key problems (401/403) are not the user's doing; other 4xx mean the input was refused.
    const ours = res.status === 429 || res.status >= 500 || res.status === 401 || res.status === 403;
    throw new (res.status === 429 ? RateLimitError : ours ? ProviderError : RejectedError)(`AI provider returned ${res.status}`);
  }
  const body = await res.json();
  const parts: { text?: string; thought?: boolean }[] = body.candidates?.[0]?.content?.parts ?? [];
  const text = parts.filter((p) => !p.thought && typeof p.text === "string").map((p) => p.text).join("");
  if (!text) throw new Error("AI reply had no text");
  return text;
}

/** Pulls the JSON object out of a reply, tolerating code fences or stray prose around it. */
export function parseJsonObject(text: string): unknown {
  const start = text.indexOf("{");
  const end = text.lastIndexOf("}");
  if (start < 0 || end <= start) throw new Error("no JSON object in reply");
  return JSON.parse(text.slice(start, end + 1));
}

/** Asks, parses and validates; one retry on bad output (D-012). A provider failure moves to the fallback provider
 *  if there is one (D-084); a rate limit without a fallback ends at once. Errors say who is to blame (classes above).
 *  `used` is the route that answered. */
export async function askValidated<T>(
  to: Route,
  system: string,
  content: Block[],
  maxTokens: number,
  validate: (raw: unknown) => T,
): Promise<{ value: T; raw: string; used: Route }> {
  let answered = false;
  let last: unknown;
  let cur = to;
  for (let attempt = 0; attempt < 3; attempt++) {
    let raw: string;
    try {
      raw = await (cur.provider === "openai" ? askOpenAI : askGemini)(cur.model, system, content, maxTokens);
    } catch (e) {
      last = e;
      if (e instanceof RejectedError) throw e; // retrying the same input won't help
      if (e instanceof ProviderError && cur.fallback) {
        cur = cur.fallback; // the other provider has its own limits
        continue;
      }
      if (e instanceof RateLimitError || attempt >= 1) break;
      continue;
    }
    answered = true;
    try {
      return { value: validate(parseJsonObject(raw)), raw, used: cur };
    } catch (e) {
      last = e;
      if (attempt >= 1) break; // one retry on bad output
    }
  }
  // If any attempt got a reply, the user's request already cost real work: not refundable.
  if (answered) throw new BadOutputError(last instanceof Error ? last.message : "bad output");
  throw last;
}
