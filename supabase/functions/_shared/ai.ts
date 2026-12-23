// The only place that talks to an AI provider. Key and models come from function secrets (D-018).
// shortcut: Gemini only (D-063). Add an adapter here if the provider changes again.
export type Block = { type: "text"; text: string } | { type: "image"; data: string }; // image = base64 JPEG

/** The provider or network failed (not the user's input): the only case where a quota unit is refunded. */
export class ProviderError extends Error {}
/** The provider rejected the input (bad image, too large): the user's doing, so no refund and no retry. */
export class RejectedError extends Error {}
/** The model answered, but not in a usable shape. Costs a unit even if a later attempt hit a provider error. */
export class BadOutputError extends Error {}

export const MEAL_MODEL = () => Deno.env.get("MEAL_MODEL") ?? "gemini-3-flash-preview";
export const WORKOUT_MODEL = () => Deno.env.get("WORKOUT_MODEL") ?? "gemini-3.1-flash-lite";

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
    throw new (ours ? ProviderError : RejectedError)(`AI provider returned ${res.status}`);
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

/** Asks, parses and validates; one retry on bad output (D-012). Errors say who is to blame (see classes above). */
export async function askValidated<T>(
  model: string,
  system: string,
  content: Block[],
  maxTokens: number,
  validate: (raw: unknown) => T,
): Promise<{ value: T; raw: string }> {
  let answered = false;
  let last: unknown;
  for (let attempt = 0; attempt < 2; attempt++) {
    let raw: string;
    try {
      raw = await askGemini(model, system, content, maxTokens);
    } catch (e) {
      last = e;
      if (e instanceof RejectedError) throw e; // retrying the same input won't help
      continue;
    }
    answered = true;
    try {
      return { value: validate(parseJsonObject(raw)), raw };
    } catch (e) {
      last = e;
    }
  }
  // If any attempt got a reply, the user's request already cost real work: not refundable.
  if (answered) throw new BadOutputError(last instanceof Error ? last.message : "bad output");
  throw last;
}
