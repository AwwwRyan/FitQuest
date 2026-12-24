// Progress rules for the AI summary (CALCULATIONS.md "Progress", D-104, D-105). Pure: no I/O, Deno-tested
// against progress_cases.json, the same cases as the app's Dart tests. Dates are YYYY-MM-DD in the profile zone.
import { addDays, type DayTotal, type Targets } from "./quests.ts";

export const RANGES = ["week", "month", "3m", "6m", "year"] as const;
export type Range = typeof RANGES[number];
export type Period = { start: string; end: string }; // inclusive

const LABEL: Record<Range, string> = {
  week: "this week", month: "this month", "3m": "last 3 months", "6m": "last 6 months", year: "this year",
};

const ymd = (iso: string) => iso.split("-").map(Number) as [number, number, number];
/** 1st of the month `k` months after the month of `iso`. */
const monthStart = (iso: string, k: number) => {
  const [y, m] = ymd(iso);
  return new Date(Date.UTC(y, m - 1 + k, 1)).toISOString().slice(0, 10);
};
export const daysBetween = (a: string, b: string) => Math.round((Date.parse(b) - Date.parse(a)) / 86400000);
const minIso = (a: string, b: string) => (a < b ? a : b);

export function periodFor(range: Range, today: string): Period {
  const [y] = ymd(today);
  const dow = (new Date(today + "T00:00:00Z").getUTCDay() + 6) % 7; // Monday = 0
  const start = {
    week: addDays(today, -dow), month: monthStart(today, 0), "3m": monthStart(today, -2),
    "6m": monthStart(today, -5), year: `${y}-01-01`,
  }[range];
  return { start, end: today };
}

/** Starts where the previous period starts, same number of days, never past the day before `p` starts. */
export function comparisonOf(range: Range, p: Period): Period {
  const n = daysBetween(p.start, p.end) + 1;
  const start = {
    week: addDays(p.start, -7), month: monthStart(p.start, -1), "3m": monthStart(p.start, -3),
    "6m": monthStart(p.start, -6), year: `${ymd(p.start)[0] - 1}-01-01`,
  }[range];
  return { start, end: minIso(addDays(start, n - 1), addDays(p.start, -1)) };
}

/** Local date of an instant in `zone` (UTC if the zone is unknown). */
export function localDate(instant: string, zone: string): string {
  try {
    return new Intl.DateTimeFormat("en-CA", { timeZone: zone, year: "numeric", month: "2-digit", day: "2-digit" })
      .format(new Date(instant));
  } catch {
    return new Date(instant).toISOString().slice(0, 10);
  }
}

export type Weight = { day: string; kg: number }; // oldest first

/** Latest entry in the period minus the latest before it (else the period's first); null without two entries. */
export function weightChange(ws: Weight[], p: Period): number | null {
  const inside = ws.filter((w) => w.day >= p.start && w.day <= p.end);
  const before = ws.filter((w) => w.day < p.start);
  if (!inside.length || (!before.length && inside.length < 2)) return null;
  const base = before.length ? before[before.length - 1] : inside[0];
  return Math.round((inside[inside.length - 1].kg - base.kg) * 10) / 10;
}

const round = (v: number) => Math.round(v);
const hm = (m: number) => `${Math.floor(m / 60)}h ${String(m % 60).padStart(2, "0")}m`;
const avg = (xs: number[]) => (xs.length ? xs.reduce((a, b) => a + b, 0) / xs.length : null);

/** Numbers only (D-104/D-105): never average calories, steps or active calories. */
export function aggregate(totals: DayTotal[], ws: Weight[], p: Period, today: string, t: Targets | null) {
  const ds = totals.filter((d) => d.day >= p.start && d.day <= p.end);
  const finishedMeals = ds.filter((d) => d.day < today && d.meals > 0); // today is half-logged
  const nights = ds.filter((d) => d.sleep_min !== null);
  const protein = avg(finishedMeals.map((d) => Number(d.protein_g)));
  const sleep = avg(nights.map((d) => d.sleep_min!));
  return {
    days: daysBetween(p.start, p.end) + 1,
    days_logged: ds.filter((d) => d.logged).length,
    workouts: ds.reduce((s, d) => s + d.workouts, 0),
    workout_days: ds.filter((d) => d.trained).length,
    run_km: Math.round(ds.reduce((s, d) => s + Number(d.run_km), 0) * 10) / 10,
    meal_days: finishedMeals.length,
    avg_protein_g: protein === null ? null : round(protein),
    ...(t
      ? {
        kcal_in_range_days: finishedMeals.filter((d) => Number(d.kcal) >= 0.9 * t.kcal && Number(d.kcal) <= 1.1 * t.kcal).length,
        protein_hit_days: ds.filter((d) => Number(d.protein_g) >= t.protein_g).length,
        water_hit_days: ds.filter((d) => d.water_ml >= t.water_ml).length,
      }
      : {}),
    nights: nights.length,
    avg_sleep: sleep === null ? null : hm(round(sleep)), // as the app shows it; the AI wrote "446 minutes" (D-109)
    nights_7h: nights.filter((d) => d.sleep_min! >= 420).length,
    weight_change_kg: weightChange(ws, p),
  };
}

export const summaryUserMessage = (
  goal: string, range: Range, cur: ReturnType<typeof aggregate>, prev: ReturnType<typeof aggregate>,
) =>
  `Goal: ${goal}\nPeriod: ${LABEL[range]}, ${cur.days} days so far\nThis period: ${JSON.stringify(cur)}\n` +
  `Previous period (${prev.days} days): ${JSON.stringify(prev)}`;

export function validateInsights(raw: unknown): string[] {
  const xs = (raw as { insights?: unknown })?.insights;
  if (!Array.isArray(xs) || xs.length !== 3) throw new Error("need 3 insights");
  return xs.map((x) => {
    if (typeof x !== "string" || x.trim().length < 1 || x.trim().length > 140) throw new Error("bad insight");
    return x.trim().replace(/!+/g, ".");
  });
}

export async function sha256(text: string): Promise<string> {
  const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(d)].map((b) => b.toString(16).padStart(2, "0")).join("");
}
