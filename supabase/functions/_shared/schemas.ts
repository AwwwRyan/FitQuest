// Strict checks on what the model returns. The bounds match the table constraints in the migration.
export type MealItem = {
  name: string; quantity_description: string; grams: number; kcal: number;
  protein_g: number; carbs_g: number; fat_g: number; fiber_g: number;
  confidence: "low" | "medium" | "high";
};
export type MealResult = { items: MealItem[]; assumptions: string[] };

export type WorkoutEntry = {
  kind: "strength" | "cardio"; exercise: string; reps: number | null; weight_kg: number | null;
  distance_km: number | null; duration_s: number | null;
};
export type WorkoutResult = { title: string | null; entries: WorkoutEntry[] };

const obj = (v: unknown): Record<string, unknown> => {
  if (typeof v !== "object" || v === null || Array.isArray(v)) throw new Error("expected an object");
  return v as Record<string, unknown>;
};
const text = (v: unknown, max: number, required = true) => {
  if (v == null && !required) return "";
  if (typeof v !== "string") throw new Error("expected text");
  const s = v.trim();
  if (required && !s) throw new Error("empty text");
  return s.slice(0, max);
};
const num = (v: unknown, min: number, max: number) => {
  if (typeof v !== "number" || !Number.isFinite(v) || v < min || v > max) throw new Error("number out of range");
  return v;
};
const optNum = (v: unknown, min: number, max: number) => (v == null ? null : num(v, min, max));
const round1 = (n: number) => Math.round(n * 10) / 10;

export function validateMeal(raw: unknown): MealResult {
  const o = obj(raw);
  if (!Array.isArray(o.items) || o.items.length > 20) throw new Error("bad items");
  const items = o.items.map((i): MealItem => {
    const x = obj(i);
    const c = x.confidence;
    return {
      name: text(x.name, 120),
      quantity_description: text(x.quantity_description, 120, false),
      grams: round1(num(x.grams, 0, 5000)),
      kcal: round1(num(x.kcal, 0, 5000)),
      protein_g: round1(num(x.protein_g, 0, 500)),
      carbs_g: round1(num(x.carbs_g, 0, 1000)),
      fat_g: round1(num(x.fat_g, 0, 500)),
      fiber_g: round1(num(x.fiber_g ?? 0, 0, 200)),
      confidence: c === "low" || c === "high" ? c : "medium",
    };
  });
  const assumptions = (Array.isArray(o.assumptions) ? o.assumptions : [])
    .filter((a): a is string => typeof a === "string").slice(0, 10).map((a) => a.trim().slice(0, 200));
  return { items, assumptions };
}

// Lenient on purpose (D-080): every exercise the model heard becomes rows. A number it could not read
// (missing, out of range, not a number) comes back null and the app flags that row for the user to fill.
// Only a reply that is not the expected shape at all fails.
const soft = (v: unknown, min: number, max: number) =>
  typeof v === "number" && Number.isFinite(v) && v >= min && v <= max ? v : null;

export function validateWorkout(raw: unknown): WorkoutResult {
  const o = obj(raw);
  if (!Array.isArray(o.entries) || o.entries.length > 60) throw new Error("bad entries");
  const entries: WorkoutEntry[] = [];
  for (const e of o.entries) {
    if (typeof e !== "object" || e === null) continue;
    const x = e as Record<string, unknown>;
    const exercise = typeof x.exercise === "string" ? x.exercise.trim().slice(0, 80) : "";
    if (!exercise) continue;
    if (entries.length >= 60) break;
    if (x.kind === "cardio") {
      const distance = soft(x.distance_km, 0.01, 1000), duration = soft(x.duration_s, 1, 172800);
      entries.push({
        kind: "cardio", exercise, reps: null, weight_kg: null,
        distance_km: distance == null ? null : Math.round(distance * 100) / 100,
        duration_s: duration == null ? null : Math.round(duration),
      });
    } else {
      const reps = soft(x.reps, 1, 1000), weight = soft(x.weight_kg, 0, 1000);
      // The model writes "sets": 3 once; one row per set is made here (small models drop repeated rows).
      const sets = Math.round(soft(x.sets, 1, 20) ?? 1);
      for (let i = 0; i < sets && entries.length < 60; i++) {
        entries.push({
          kind: "strength", exercise, reps: reps == null ? null : Math.round(reps),
          weight_kg: weight == null ? null : round1(weight), distance_km: null, duration_s: null,
        });
      }
    }
  }
  const title = typeof o.title === "string" ? o.title.trim().slice(0, 80) || null : null;
  return { title, entries };
}
