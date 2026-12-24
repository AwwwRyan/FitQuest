// Weekly quest rules (CALCULATIONS.md "Weekly quests", D-100, D-102). Pure: no I/O, Deno-tested.

export const KINDS = ["log", "train", "protein", "water", "sleep", "calories", "weight", "cardio", "steps"] as const;
export type Kind = typeof KINDS[number];

/** One row of the day_totals RPC. */
export type DayTotal = {
  day: string; logged: boolean; meals: number; kcal: number; protein_g: number; water_ml: number;
  sleep_min: number | null; weighed: boolean; trained: boolean; workouts: number; cardio_km: number; run_km: number; steps: number | null;
};
export type Targets = { kcal: number; protein_g: number; water_ml: number };
export type Candidate = { kind: Kind; target: number; last: number; base: number };
export type Pick = { kind: Kind; why: string };
export type QuestRow = Candidate & { slot: number; why: string; reward: "freeze" | "badge"; source: "ai" | "rules" };

const clamp = (v: number, lo: number, hi: number) => Math.min(hi, Math.max(lo, v));
const roundHalfUp = (v: number) => Math.floor(v + 0.5);

/** Checks the app's targets; null if absent, throws if present but invalid. */
export function readTargets(v: unknown): Targets | null {
  if (v === undefined || v === null) return null;
  const t = v as Record<string, unknown>;
  const ok = (x: unknown, lo: number, hi: number) => Number.isInteger(x) && (x as number) >= lo && (x as number) <= hi;
  if (typeof v !== "object" || !ok(t.kcal, 1200, 10000) || !ok(t.protein_g, 20, 250) || !ok(t.water_ml, 500, 10500)) {
    throw new Error("bad targets");
  }
  return { kcal: t.kcal as number, protein_g: t.protein_g as number, water_ml: t.water_ml as number };
}

/** Candidates from last week (the 7 days before week_start) and the 3 weeks before it.
 *  `history` = day_totals for those 28 days, oldest first. */
export function candidates(history: DayTotal[], targets: Targets | null): Candidate[] {
  const last = history.slice(-7), earlier = history.slice(0, -7);
  const count = (f: (d: DayTotal) => boolean) => last.filter(f).length;
  const days = (kind: Kind, n: number, hi = 7): Candidate =>
    ({ kind, last: n, base: n, target: clamp(n + 1, 2, hi) });
  const out: Candidate[] = [
    days("log", count((d) => d.logged)),
    days("train", count((d) => d.trained)),
  ];
  if (targets) {
    out.push(days("protein", count((d) => d.protein_g >= targets.protein_g)));
    out.push(days("water", count((d) => d.water_ml >= targets.water_ml)));
  }
  out.push(days("sleep", count((d) => (d.sleep_min ?? 0) >= 420)));
  if (targets) {
    out.push(days("calories", count((d) => d.meals > 0 && d.kcal >= 0.9 * targets.kcal && d.kcal <= 1.1 * targets.kcal)));
  }
  out.push(days("weight", count((d) => d.weighed), 3)); // never asks for daily weighing (D-102)

  const km = (ds: DayTotal[]) => ds.reduce((s, d) => s + Number(d.cardio_km), 0);
  const lastKm = km(last);
  const base = lastKm > 0 ? lastKm : km(earlier) / 3;
  if (base > 0) {
    out.push({ kind: "cardio", last: roundHalfUp(lastKm), base, target: clamp(Math.ceil(base * 1.1 - 1e-9), 1, 500) });
  }

  const stepDays = last.filter((d) => d.steps !== null && d.steps > 0);
  if (stepDays.length >= 4) {
    const avg = Math.min(100000, roundHalfUp(stepDays.reduce((s, d) => s + d.steps!, 0) / stepDays.length));
    out.push({ kind: "steps", last: avg, base: avg, target: clamp(Math.ceil((avg * 1.05) / 500) * 500, 1000, 50000) });
  }
  return out;
}

/** The AI's reply is valid when it names exactly 3 different candidate kinds, each with a short reason. */
export function validatePicks(raw: unknown, cands: Candidate[]): Pick[] {
  const qs = (raw as { quests?: unknown })?.quests;
  if (!Array.isArray(qs) || qs.length !== 3) throw new Error("need exactly 3 quests");
  const allowed = new Set(cands.map((c) => c.kind));
  const seen = new Set<string>();
  return qs.map((q) => {
    const kind = (q as { kind?: unknown })?.kind, why = (q as { why?: unknown })?.why;
    if (typeof kind !== "string" || !allowed.has(kind as Kind) || seen.has(kind)) throw new Error("bad kind");
    if (typeof why !== "string" || why.trim().length < 1 || why.trim().length > 120) throw new Error("bad why");
    seen.add(kind);
    return { kind: kind as Kind, why: why.trim().replace(/!+/g, ".") }; // calm coach voice, no exclamation marks
  });
}

/** Fallback (D-098): 3 candidates at random, template reasons. `rand(n)` returns 0..n-1. */
export function randomPicks(cands: Candidate[], rand: (n: number) => number): Pick[] {
  const pool = [...cands], out: Pick[] = [];
  while (out.length < 3 && pool.length) {
    const c = pool.splice(rand(pool.length), 1)[0];
    out.push({ kind: c.kind, why: templateWhy(c) });
  }
  return out;
}

export function templateWhy(c: Candidate): string {
  // Nothing last week: never quote a zero back at the person (D-109).
  if (c.last === 0) return `A fresh start this week: aim for ${c.target} ${PHRASE[c.kind]}.`;
  switch (c.kind) {
    case "sleep": return `Last week: ${c.last} nights of 7 h or more. Aim for ${c.target}.`;
    case "cardio": return `Last week: ${c.last} km. About 10% more.`;
    case "steps": return `Last week you averaged ${c.last} steps a day.`;
    default: return `Last week: ${c.last} of 7 days. Aim for ${c.target}.`;
  }
}

/** Slots in pick order. The biggest step-up gives a freeze (ties: lower slot); each other quest gives its
 *  kind's badge unless already earned, else a freeze. */
export function assignRewards(picks: Pick[], cands: Candidate[], earnedKinds: Set<string>, source: "ai" | "rules"): QuestRow[] {
  const rows = picks.map((p, i) => {
    const c = cands.find((c) => c.kind === p.kind)!;
    // Steps numbers never reach the AI (D-105), and a zero last week is never quoted (D-109): template reasons.
    return { ...c, slot: i + 1, why: c.kind === "steps" || c.last === 0 ? templateWhy(c) : p.why, source };
  });
  let hardest = 0;
  rows.forEach((r, i) => {
    if (r.target / Math.max(r.base, 1) > rows[hardest].target / Math.max(rows[hardest].base, 1)) hardest = i;
  });
  return rows.map((r, i) => ({ ...r, reward: i === hardest || earnedKinds.has(r.kind) ? "freeze" : "badge" }));
}

/** Monday (YYYY-MM-DD) of the week containing `now` in `zone`; UTC if the zone is unknown. */
export function weekStart(now: Date, zone: string): string {
  let local: string;
  try {
    local = new Intl.DateTimeFormat("en-CA", { timeZone: zone, year: "numeric", month: "2-digit", day: "2-digit" }).format(now);
  } catch {
    local = now.toISOString().slice(0, 10);
  }
  const d = new Date(local + "T00:00:00Z");
  d.setUTCDate(d.getUTCDate() - ((d.getUTCDay() + 6) % 7));
  return d.toISOString().slice(0, 10);
}

export const addDays = (iso: string, n: number) => {
  const d = new Date(iso + "T00:00:00Z");
  d.setUTCDate(d.getUTCDate() + n);
  return d.toISOString().slice(0, 10);
};

const PHRASE: Record<Kind, string> = {
  log: "days with anything logged", train: "days trained", protein: "days at the protein target",
  water: "days at the water target", sleep: "nights of 7 h or more",
  calories: "days with calories within 10% of the target", weight: "days weighed", cardio: "km of cardio",
  steps: "steps a day",
};
export const questsUserMessage = (goal: string, cands: Candidate[]) =>
  `Goal: ${goal}\nCandidates:\n` +
  cands.map((c) => c.kind === "steps"
    ? "steps: available (numbers are private; write a short generic reason)"
    : `${c.kind} (${PHRASE[c.kind]}): last week ${c.last === 0 ? "none" : c.last}, target ${c.target}`).join("\n");
