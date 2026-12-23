// Runs the AI prompt test bench against the real providers (D-083), using the same prompts, routing and
// validators the Edge Functions use. Nothing is deployed and no app data is touched.
//
//   node --experimental-strip-types supabase/evals/run.mts [--only workout|meal] [--repeat N] [--grep text]
//
// Keys come from supabase/evals/.env.local (git-ignored), never from the command line:
//   OPENAI_API_KEY=...  OPENAI_BASE_URL=...  OPENAI_WORKOUT_MODEL=...  OPENAI_MEAL_MODEL=...  GEMINI_API_KEY=...
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, "..", "..");

// --- env: the functions read Deno.env; give them the same values from the local file
const env = new Map<string, string>();
const envFile = join(here, ".env.local");
if (!existsSync(envFile)) {
  console.error(`Missing ${envFile}. See the header of this file.`);
  process.exit(1);
}
for (const line of readFileSync(envFile, "utf8").split(/\r?\n/)) {
  const m = line.match(/^\s*([A-Z0-9_]+)\s*=\s*(.*?)\s*$/);
  if (m) env.set(m[1], m[2].replace(/^["']|["']$/g, ""));
}
(globalThis as Record<string, unknown>).Deno = { env: { get: (k: string) => env.get(k) } };

const ai = await import("../functions/_shared/ai.ts");
const { MEAL_SYSTEM, WORKOUT_SYSTEM } = await import("../functions/_shared/prompts.ts");
const { validateMeal, validateWorkout } = await import("../functions/_shared/schemas.ts");
const { workoutCases, mealCases } = await import("./cases.ts");
type Row = import("./cases.ts").Row;

// --- args
const args = process.argv.slice(2);
const arg = (name: string) => {
  const i = args.indexOf(name);
  return i >= 0 ? args[i + 1] : undefined;
};
const only = arg("--only");
const repeat = Number(arg("--repeat") ?? 1);
const grep = arg("--grep")?.toLowerCase();
// Free tiers allow few requests a minute (gpt-oss-20b on the user's host: 10). Space calls per provider and
// wait out a 429 instead of counting it as a model failure.
const rpm = { openai: Number(arg("--rpm") ?? 9), gemini: Number(arg("--gemini-rpm") ?? 4) };
const nextSlot = { openai: 0, gemini: 0 };
async function gate(p: "openai" | "gemini") {
  const now = Date.now();
  const at = Math.max(now, nextSlot[p]);
  nextSlot[p] = at + 60_000 / rpm[p];
  if (at > now) await new Promise((r) => setTimeout(r, at - now));
}
// Every outgoing call, retries inside askValidated included, waits for its provider's slot.
const realFetch = globalThis.fetch;
globalThis.fetch = (async (input: string | URL | Request, init?: RequestInit) => {
  await gate(String(input instanceof Request ? input.url : input).includes("googleapis.com") ? "gemini" : "openai");
  return realFetch(input, init);
}) as typeof fetch;

async function ask<T>(to: { provider: "openai" | "gemini"; model: string }, system: string, content: unknown[], validate: (raw: unknown) => T) {
  for (let attempt = 0; ; attempt++) {
    try {
      const t = Date.now();
      const r = await ai.askValidated(to, system, content as never, 4096, validate);
      return { ...r, ms: Date.now() - t }; // the call alone, not the rate-limit wait
    } catch (e) {
      if (attempt < 4 && e instanceof Error && e.message.includes("429")) {
        await new Promise((r) => setTimeout(r, 20_000));
        continue;
      }
      throw e;
    }
  }
}

// --- name matching, the way the app does it: lower case, hyphen = space, a plural "s" ignored
const norm = (s: string) => {
  const t = s.toLowerCase().replace(/[-_]/g, " ").replace(/\s+/g, " ").trim();
  return t.endsWith("s") && !t.endsWith("ss") ? t.slice(0, -1) : t;
};
const names = (ex: string | string[]) => (Array.isArray(ex) ? ex : [ex]).map(norm);
const near = (a: number | null, b: number | null, tol: number) => (a == null || b == null ? a === b : Math.abs(a - b) <= tol);

type Entry = { kind: string; exercise: string; reps: number | null; weight_kg: number | null; distance_km: number | null; duration_s: number | null };

function scoreWorkout(c: (typeof workoutCases)[number], entries: Entry[]) {
  const problems: string[] = [];
  let expectedEx = 0, foundEx = 0, setsOk = 0, numsOk = 0;
  if (c.empty) return { pass: entries.length === 0, problems: entries.length ? [`expected nothing, got ${entries.length} rows`] : [], expectedEx, foundEx, setsOk, numsOk, extras: 0 };

  const claimed = new Set<number>();
  // group expected strength rows by exercise (first alias is the key)
  const groups = new Map<string, Row[]>();
  for (const r of c.strength ?? []) {
    const k = names(r.ex)[0];
    groups.set(k, [...(groups.get(k) ?? []), r]);
  }
  for (const [, rows] of groups) {
    expectedEx++;
    const ok = names(rows[0].ex);
    const label = ok[0];
    const idx = entries.map((e, i) => [e, i] as const).filter(([e]) => e.kind === "strength" && ok.includes(norm(e.exercise)));
    if (!idx.length) {
      problems.push(`missing ${label}`);
      continue;
    }
    foundEx++;
    idx.forEach(([, i]) => claimed.add(i));
    const want = rows.flatMap((r) => Array(r.sets ?? 1).fill(r) as Row[]);
    const got = idx.map(([e]) => e);
    const countKnown = rows.every((r) => r.sets !== undefined);
    if (!countKnown || got.length === want.length) setsOk++;
    else problems.push(`${label}: ${got.length} sets, want ${want.length}`);
    const numbersRight = got.length === want.length &&
      want.every((w, i) => (w.reps === undefined || near(got[i].reps, w.reps, 0)) && (w.kg === undefined || near(got[i].weight_kg, w.kg, 0.6)));
    if (numbersRight) numsOk++;
    else if (got.length === want.length) {
      const bad = want.findIndex((w, i) => !((w.reps === undefined || near(got[i].reps, w.reps, 0)) && (w.kg === undefined || near(got[i].weight_kg, w.kg, 0.6))));
      problems.push(`${label} set ${bad + 1}: got ${got[bad].reps}×${got[bad].weight_kg}, want ${want[bad].reps}×${want[bad].kg}`);
    }
  }
  for (const want of c.cardio ?? []) {
    expectedEx++;
    const ok = names(want.ex);
    const i = entries.findIndex((e, j) => !claimed.has(j) && e.kind === "cardio" && ok.includes(norm(e.exercise)));
    if (i < 0) {
      problems.push(`missing ${ok[0]}`);
      continue;
    }
    foundEx++;
    setsOk++;
    claimed.add(i);
    const e = entries[i];
    const kmOk = want.km === undefined || near(e.distance_km, want.km, Math.max(0.1, (want.km ?? 0) * 0.03));
    const minOk = want.min === undefined || near(e.duration_s == null ? null : e.duration_s / 60, want.min, 0.5);
    if (kmOk && minOk) numsOk++;
    else problems.push(`${ok[0]}: got ${e.distance_km} km ${e.duration_s} s, want ${want.km} km ${want.min} min`);
  }
  const extraNames = [...new Set(entries.filter((_, i) => !claimed.has(i)).map((e) => e.exercise))];
  if (extraNames.length) problems.push(`extra: ${extraNames.join(", ")}`);
  const pass = !problems.length;
  return { pass, problems, expectedEx, foundEx, setsOk, numsOk, extras: extraNames.length };
}

type Item = { name: string; kcal: number; protein_g: number };
function scoreMeal(c: (typeof mealCases)[number], items: Item[]) {
  const problems: string[] = [];
  if (c.empty) return { pass: items.length === 0, problems: items.length ? [`expected nothing, got ${items.map((i) => i.name).join(", ")}`] : [], kcalOk: true, proteinOk: true, itemsOk: true };
  const all = items.map((i) => i.name.toLowerCase());
  let itemsOk = true;
  for (const words of c.items ?? []) {
    if (!all.some((n) => words.some((w) => n.includes(w)))) {
      itemsOk = false;
      problems.push(`missing ${words[0]}`);
    }
  }
  const kcal = items.reduce((s, i) => s + i.kcal, 0), protein = items.reduce((s, i) => s + i.protein_g, 0);
  const kcalOk = !c.kcal || (kcal >= c.kcal[0] && kcal <= c.kcal[1]);
  const proteinOk = !c.protein || (protein >= c.protein[0] && protein <= c.protein[1]);
  if (!kcalOk) problems.push(`kcal ${Math.round(kcal)} not in ${c.kcal}`);
  if (!proteinOk) problems.push(`protein ${Math.round(protein)} not in ${c.protein}`);
  if (!items.length) problems.push("no items");
  return { pass: !problems.length, problems, kcalOk, proteinOk, itemsOk };
}

// --- run, a few at a time
async function pool<T>(jobs: (() => Promise<T>)[], n: number) {
  const out: T[] = [];
  let next = 0;
  await Promise.all(Array.from({ length: n }, async () => {
    while (next < jobs.length) {
      const i = next++;
      out[i] = await jobs[i]();
      const r = out[i] as unknown as Result;
      const line = `${r.pass ? "PASS" : "FAIL"}  ${r.id.padEnd(26)} ${(r.ms / 1000).toFixed(1).padStart(5)}s  ${r.provider}`;
      console.log(r.pass ? line : `${line}  ${(r.error ?? r.problems.join("; ")).slice(0, 220)}`);
    }
  }));
  return out;
}

type Result = { id: string; run: number; pass: boolean; problems: string[]; ms: number; provider: string; model: string; output?: unknown; error?: string; score?: Record<string, unknown> };
const jobs: (() => Promise<Result>)[] = [];
const pick = (id: string) => !grep || id.toLowerCase().includes(grep);

for (let run = 1; run <= repeat; run++) {
  if (only !== "meal") {
    for (const c of workoutCases.filter((c) => pick(c.id))) {
      jobs.push(async () => {
        const to = { ...ai.route("workout", false), fallback: undefined }; // score the chosen model only
        const t0 = Date.now(); // includes waiting for a rate-limit slot
        try {
          const { value, ms } = await ask(to, WORKOUT_SYSTEM, [{ type: "text", text: `Workout description:\n${c.text}` }], validateWorkout);
          const s = scoreWorkout(c, value.entries as Entry[]);
          return { id: c.id, run, pass: s.pass, problems: s.problems, ms, ...to, output: value, score: s };
        } catch (e) {
          return { id: c.id, run, pass: false, problems: ["error"], ms: Date.now() - t0, ...to, error: e instanceof Error ? `${e.constructor.name}: ${e.message}` : String(e) };
        }
      });
    }
  }
  if (only !== "workout") {
    for (const c of mealCases.filter((c) => pick(c.id))) {
      jobs.push(async () => {
        const content: { type: "text"; text: string }[] | ({ type: "image"; data: string } | { type: "text"; text: string })[] = [];
        if (c.photo) content.push({ type: "image", data: readFileSync(join(root, "assets", "images", c.photo)).toString("base64") });
        content.push({ type: "text", text: c.note ? `Note from the user: ${c.note}` : "No note. Estimate from the photo." });
        const to = { ...ai.route("meal", !!c.photo), fallback: undefined };
        const t0 = Date.now();
        try {
          const { value, ms } = await ask(to, MEAL_SYSTEM, content, validateMeal);
          const s = scoreMeal(c, value.items as Item[]);
          return { id: c.id, run, pass: s.pass, problems: s.problems, ms, ...to, output: value, score: s };
        } catch (e) {
          return { id: c.id, run, pass: false, problems: ["error"], ms: Date.now() - t0, ...to, error: e instanceof Error ? `${e.constructor.name}: ${e.message}` : String(e) };
        }
      });
    }
  }
}

const results = await pool(jobs, 4);

// --- report (each line was printed as it finished)
const sum = (rs: Result[], f: (s: Record<string, number>) => number) => rs.reduce((a, r) => a + (r.score ? f(r.score as Record<string, number>) : 0), 0);
const w = results.filter((r) => r.id.startsWith("w")), m = results.filter((r) => !r.id.startsWith("w"));
const pct = (a: number, b: number) => (b ? `${Math.round((100 * a) / b)}%` : "-");
const avg = (rs: Result[]) => (rs.length ? (rs.reduce((a, r) => a + r.ms, 0) / rs.length / 1000).toFixed(1) + "s" : "-");
console.log("");
if (w.length) {
  const ex = sum(w, (s) => s.expectedEx);
  console.log(`Workouts  pass ${pct(w.filter((r) => r.pass).length, w.length)} (${w.filter((r) => r.pass).length}/${w.length})  exercises found ${pct(sum(w, (s) => s.foundEx), ex)}  set counts ${pct(sum(w, (s) => s.setsOk), ex)}  numbers ${pct(sum(w, (s) => s.numsOk), ex)}  extras ${sum(w, (s) => s.extras)}  errors ${w.filter((r) => r.error).length}  avg ${avg(w)}`);
}
if (m.length) {
  const scored = m.filter((r) => r.score);
  console.log(`Meals     pass ${pct(m.filter((r) => r.pass).length, m.length)} (${m.filter((r) => r.pass).length}/${m.length})  items ${pct(scored.filter((r) => (r.score as { itemsOk: boolean }).itemsOk).length, m.length)}  kcal in range ${pct(scored.filter((r) => (r.score as { kcalOk: boolean }).kcalOk).length, m.length)}  protein in range ${pct(scored.filter((r) => (r.score as { proteinOk: boolean }).proteinOk).length, m.length)}  errors ${m.filter((r) => r.error).length}  avg ${avg(m)}`);
}
const dir = join(here, "results");
mkdirSync(dir, { recursive: true });
const file = join(dir, `${new Date().toISOString().replace(/[:.]/g, "-")}.json`);
writeFileSync(file, JSON.stringify(results, null, 2));
console.log(`\nFull outputs: ${file}`);
