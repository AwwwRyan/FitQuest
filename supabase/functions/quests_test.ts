import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import {
  assignRewards, candidates, type DayTotal, questsUserMessage, randomPicks, readTargets, templateWhy, validatePicks, weekStart,
} from "./_shared/quests.ts";

const T = { kcal: 2000, protein_g: 120, water_ml: 2500 };
const day = (o: Partial<DayTotal> = {}): DayTotal => ({
  day: "2026-12-01", logged: false, meals: 0, kcal: 0, protein_g: 0, water_ml: 0, sleep_min: null,
  weighed: false, trained: false, workouts: 0, cardio_km: 0, run_km: 0, steps: null, ...o,
});
const weeks = (lastWeek: DayTotal[], earlier: DayTotal[] = []) =>
  [...Array(21 - earlier.length).fill(day()), ...earlier, ...lastWeek];
const kinds = (h: DayTotal[], t = T) => Object.fromEntries(candidates(h, t).map((c) => [c.kind, c]));

Deno.test("all-zero week: day targets start at 2, no cardio or steps", () => {
  const c = kinds(weeks(Array(7).fill(day())));
  assertEquals(c.log.target, 2);
  assertEquals(c.train.target, 2);
  assertEquals(c.weight.target, 2);
  assertEquals("cardio" in c || "steps" in c, false);
});

Deno.test("last = 7 stays 7; weight caps at 3", () => {
  const c = kinds(weeks(Array(7).fill(day({ logged: true, weighed: true }))));
  assertEquals(c.log.target, 7);
  assertEquals(c.weight.target, 3);
});

Deno.test("no targets leaves out protein, water and calories", () => {
  const c = Object.fromEntries(candidates(weeks(Array(7).fill(day())), null).map((x) => [x.kind, x]));
  assertEquals(["protein", "water", "calories"].some((k) => k in c), false);
  assertEquals("log" in c, true);
});

Deno.test("calorie band edges count both ways; days without meals never count", () => {
  const w = [day({ meals: 1, kcal: 1800 }), day({ meals: 1, kcal: 2200 }), day({ meals: 1, kcal: 1799 }),
    day({ meals: 1, kcal: 2201 }), day({ meals: 0, kcal: 2000 }), day(), day()];
  assertEquals(kinds(weeks(w)).calories.last, 2);
});

Deno.test("sleep: 420 minutes counts, 419 doesn't", () => {
  const w = [day({ sleep_min: 420 }), day({ sleep_min: 419 }), ...Array(5).fill(day())];
  assertEquals(kinds(weeks(w)).sleep.last, 1);
});

Deno.test("cardio: 10 km gives 11; only 2-4 weeks ago uses the weekly average", () => {
  const ten = [day({ cardio_km: 10 }), ...Array(6).fill(day())];
  assertEquals(kinds(weeks(ten)).cardio.target, 11);
  const old = kinds(weeks(Array(7).fill(day()), [day({ cardio_km: 30 })]));
  assertEquals(old.cardio.target, 11); // 30 / 3 = 10 -> 11
  assertEquals(old.cardio.last, 0);
});

Deno.test("steps: needs 4 days with steps; target rounds up to 500", () => {
  const three = [...Array(3).fill(day({ steps: 6000 })), ...Array(4).fill(day())];
  assertEquals("steps" in kinds(weeks(three)), false);
  const four = [...Array(4).fill(day({ steps: 6000 })), ...Array(3).fill(day())];
  assertEquals(kinds(weeks(four)).steps.target, 6500); // 6300 -> 6500
});

Deno.test("targets: absent is null, out of range throws", () => {
  assertEquals(readTargets(undefined), null);
  assertEquals(readTargets({ kcal: 8750, protein_g: 250, water_ml: 10500 })?.kcal, 8750);
  assertThrows(() => readTargets({ kcal: 900, protein_g: 120, water_ml: 2500 }));
  assertThrows(() => readTargets({ kcal: 2000, protein_g: "120", water_ml: 2500 }));
});

Deno.test("AI reply: exactly 3 distinct candidate kinds with short reasons", () => {
  const c = candidates(weeks(Array(7).fill(day())), T);
  const ok = { quests: [{ kind: "log", why: " a " }, { kind: "train", why: "b" }, { kind: "sleep", why: "c" }] };
  assertEquals(validatePicks(ok, c)[0].why, "a");
  assertThrows(() => validatePicks({ quests: ok.quests.slice(0, 2) }, c));
  assertThrows(() => validatePicks({ quests: [ok.quests[0], ok.quests[0], ok.quests[1]] }, c));
  assertThrows(() => validatePicks({ quests: [{ kind: "cardio", why: "x" }, ok.quests[1], ok.quests[2]] }, c));
  assertThrows(() => validatePicks({ quests: [{ kind: "log", why: "x".repeat(121) }, ok.quests[1], ok.quests[2]] }, c));
});

Deno.test("fallback: 3 different kinds with template reasons", () => {
  const c = candidates(weeks(Array(7).fill(day())), T);
  const p = randomPicks(c, () => 0);
  assertEquals(new Set(p.map((x) => x.kind)).size, 3);
  assertEquals(p[0].why, "A fresh start this week: aim for 2 days with anything logged.");
});

Deno.test("rewards: biggest step-up gets the freeze, ties go to the lower slot, earned badges become freezes", () => {
  const w = [...Array(3).fill(day({ logged: true, trained: true })), ...Array(4).fill(day())];
  const c = candidates(weeks(w), T); // log 3->4, train 3->4, sleep 0->2
  const picks = [{ kind: "log", why: "a" }, { kind: "train", why: "b" }, { kind: "sleep", why: "c" }] as const;
  const r = assignRewards([...picks], c, new Set(), "ai");
  assertEquals(r.map((x) => x.reward), ["badge", "badge", "freeze"]);
  const tie = assignRewards([picks[0], picks[1]], c, new Set(), "ai");
  assertEquals(tie.map((x) => x.reward), ["freeze", "badge"]);
  const earned = assignRewards([...picks], c, new Set(["log"]), "rules");
  assertEquals(earned.map((x) => x.reward), ["freeze", "badge", "freeze"]);
  assertEquals(earned.map((x) => x.slot), [1, 2, 3]);
});

Deno.test("week start is the Monday in the user's zone; unknown zone is UTC", () => {
  // Sunday 20:00 UTC is already Monday in Kolkata.
  const t = new Date("2026-12-27T20:00:00Z");
  assertEquals(weekStart(t, "Asia/Kolkata"), "2026-12-28");
  assertEquals(weekStart(t, "UTC"), "2026-12-21");
  assertEquals(weekStart(t, "Not/AZone"), "2026-12-21");
});

Deno.test("steps numbers never reach the AI; the steps reason is always the template", () => {
  const w = Array(7).fill(day({ steps: 6123 }));
  const c = candidates(weeks(w), T);
  const msg = questsUserMessage("maintain", c);
  assertEquals(msg.includes("6123"), false);
  assertEquals(msg.includes("steps: available"), true);
  const r = assignRewards([{ kind: "steps", why: "AI text" }], c, new Set(), "ai");
  assertEquals(r[0].why, templateWhy(c.find((x) => x.kind === "steps")!));
});

Deno.test("a zero last week gets the app's reason and is sent as none; '!' never reaches the user", () => {
  const c = candidates(weeks(Array(7).fill(day())), T);
  const train = c.find((x) => x.kind === "train")!;
  assertEquals(questsUserMessage("maintain", c).includes("train (days trained): last week none, target 2"), true);
  const r = assignRewards([{ kind: "train", why: "AI text" }], c, new Set(), "ai");
  assertEquals(r[0].why, "A fresh start this week: aim for 2 days trained.");
  assertEquals(templateWhy(train), r[0].why);
  const picks = validatePicks({ quests: [{ kind: "log", why: "Go!" }, { kind: "train", why: "a" }, { kind: "weight", why: "b" }] }, c);
  assertEquals(picks[0].why, "Go.");
});
