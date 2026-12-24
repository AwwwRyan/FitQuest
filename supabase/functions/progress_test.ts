import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import cases from "./progress_cases.json" with { type: "json" };
import {
  aggregate, comparisonOf, localDate, periodFor, type Range, summaryUserMessage, validateInsights, weightChange,
} from "./_shared/progress.ts";
import type { DayTotal } from "./_shared/quests.ts";

Deno.test("periods and comparison periods match the shared cases", () => {
  for (const c of cases) {
    const p = periodFor(c.range as Range, c.today);
    assertEquals(p, { start: c.start, end: c.today }, c.note);
    assertEquals(comparisonOf(c.range as Range, p), { start: c.cmp_start, end: c.cmp_end }, c.note);
  }
});

const day = (d: string, o: Partial<DayTotal> = {}): DayTotal => ({
  day: d, logged: false, meals: 0, kcal: 0, protein_g: 0, water_ml: 0, sleep_min: null,
  weighed: false, trained: false, workouts: 0, cardio_km: 0, run_km: 0, steps: null, ...o,
});
const T = { kcal: 2000, protein_g: 120, water_ml: 2500 };

Deno.test("aggregate: today's half-logged food is left out; no average calories or steps", () => {
  const ts = [
    day("2026-12-21", { logged: true, meals: 3, kcal: 2000, protein_g: 130, trained: true, workouts: 1, run_km: 5.04, steps: 9000 }),
    day("2026-12-22", { logged: true, meals: 2, kcal: 1500, protein_g: 90, sleep_min: 450, water_ml: 3000 }),
    day("2026-12-23", { logged: true, meals: 1, kcal: 400, protein_g: 20, sleep_min: 380 }),
  ];
  const a = aggregate(ts, [], { start: "2026-12-21", end: "2026-12-23" }, "2026-12-23", T);
  assertEquals(a, {
    days: 3, days_logged: 3, workouts: 1, workout_days: 1, run_km: 5,
    meal_days: 2, avg_protein_g: 110, kcal_in_range_days: 1, protein_hit_days: 1, water_hit_days: 1,
    nights: 2, avg_sleep: "6h 55m", nights_7h: 1, weight_change_kg: null,
  });
  const msg = summaryUserMessage("lose", "week", a, a);
  for (const banned of ["kcal\"", "steps", "9000"]) assertEquals(msg.includes(banned), false, banned);
  assertEquals("kcal_in_range_days" in aggregate(ts, [], { start: "2026-12-21", end: "2026-12-23" }, "2026-12-23", null), false);
});

Deno.test("weight change needs two entries; uses the latest before the period", () => {
  const p = { start: "2026-12-21", end: "2026-12-23" };
  assertEquals(weightChange([{ day: "2026-12-22", kg: 72 }], p), null);
  assertEquals(weightChange([{ day: "2026-12-10", kg: 72.5 }, { day: "2026-12-22", kg: 72.3 }], p), -0.2);
  assertEquals(weightChange([{ day: "2026-12-21", kg: 72 }, { day: "2026-12-23", kg: 72 }], p), 0);
  assertEquals(weightChange([{ day: "2026-12-10", kg: 72 }], p), null);
});

Deno.test("insights: exactly 3 strings of 1-140 characters", () => {
  assertEquals(validateInsights({ insights: [" a ", "b", "c"] }), ["a", "b", "c"]);
  assertThrows(() => validateInsights({ insights: ["a", "b"] }));
  assertThrows(() => validateInsights({ insights: ["a", "b", "x".repeat(141)] }));
  assertThrows(() => validateInsights({ insights: ["a", "b", 3] }));
});

Deno.test("local date follows the zone; unknown zone is UTC", () => {
  assertEquals(localDate("2026-12-21T20:00:00Z", "Asia/Kolkata"), "2026-12-22");
  assertEquals(localDate("2026-12-21T20:00:00Z", "Not/AZone"), "2026-12-21");
});

Deno.test("insights: '!' becomes '.'", () => {
  assertEquals(validateInsights({ insights: ["Great week!", "Keep going!!", "Sleep held."] })[0], "Great week.");
});
