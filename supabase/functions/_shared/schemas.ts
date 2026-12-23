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

export function validateWorkout(raw: unknown): WorkoutResult {
  const o = obj(raw);
  if (!Array.isArray(o.entries) || o.entries.length > 60) throw new Error("bad entries");
  const entries = o.entries.map((e): WorkoutEntry => {
    const x = obj(e);
    const exercise = text(x.exercise, 80);
    if (x.kind === "strength") {
      return {
        kind: "strength", exercise, reps: Math.round(num(x.reps, 1, 1000)),
        weight_kg: round1(num(x.weight_kg, 0, 1000)), distance_km: null, duration_s: null,
      };
    }
    if (x.kind === "cardio") {
      const distance = optNum(x.distance_km, 0, 1000);
      const duration = optNum(x.duration_s, 1, 172800);
      if (distance == null && duration == null) throw new Error("cardio needs distance or duration");
      return {
        kind: "cardio", exercise, reps: null, weight_kg: null,
        distance_km: distance == null ? null : Math.round(distance * 100) / 100,
        duration_s: duration == null ? null : Math.round(duration),
      };
    }
    throw new Error("bad kind");
  });
  const title = o.title == null ? null : text(o.title, 80, false) || null;
  return { title, entries };
}
