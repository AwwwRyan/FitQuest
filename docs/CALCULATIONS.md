# Calculations

## Daily targets (Phase 1): pure function `calculateTargets`

Reviewed with two EGM Goldfish reviewers (implementation-readiness, zoom-out); findings folded in below (D-036, D-037).

**Inputs** (metric, `double` for numbers): `sex` (`male` | `female`, binary, D-036), `dateOfBirth` and `today` (date-only: only year/month/day are read, so time-of-day and UTC offsets never matter; `today` is the user's local date, passed in, the function never reads the clock), `heightCm`, `weightKg` (latest weight entry), `activity` (enum `sedentary | light | moderate | active | veryActive`), `goal` (enum `lose | maintain | gain`).

**Steps, in order:**
1. `age` = whole years from `dateOfBirth` to `today`. A birthday on Feb 29 counts as reached on Mar 1 in non-leap years.
2. BMR (Mifflin-St Jeor) = `10*weightKg + 6.25*heightCm - 5*age + s`; `s = +5` male, `-161` female.
3. TDEE = BMR x multiplier: 1.2 / 1.375 / 1.55 / 1.725 / 1.9.
4. Goal adjustment: lose -500, maintain 0, gain +250 (D-009). **Safety guard (confirmed, D-045):** if BMI = `weightKg / (heightCm/100)^2` is below 18.5, `lose` is treated as `maintain` and `adjustmentOverridden` is true.
5. `raw = TDEE + adjustment`. Floor: 1500 male, 1200 female (D-028). `kcalUnrounded = max(raw, floor)`. `floorApplied = raw < floor` (strictly less, evaluated before rounding). The floor can exceed TDEE for small, sedentary people; that is accepted and the UI says the floor was applied.
6. `kcal` = round half up to nearest 10 of `kcalUnrounded`, computed as `floor(x/10 + 0.5 + 1e-9) * 10` (D-029). Floors are multiples of 10, so rounding never goes below the floor.
7. `proteinG` = round half up to nearest 5 of `1.8 * weightKg` (same method), capped at 250 g (D-010; cap is [CLAUDE-CODE], D-037).
8. `waterMl` = round half up to nearest 250 of `35 * weightKg` (D-057). Independent of goal, activity and calories.

**Output:** `Targets { kcal, proteinG, waterMl, bmr, tdee, floorApplied, adjustmentOverridden }`. `bmr` and `tdee` are unrounded doubles.

**Invalid input:** throws `InvalidTargetInput(field)` (a plain Dart exception). Bounds inclusive: height 100-250 cm, weight 30-300 kg, age 18-100 (confirmed, D-045; kept as one constant), `dateOfBirth` not after `today`. NaN and infinity are rejected. The profile form prevents these values; the exception is the last line of defence.

**Rules:**
- Nothing rewards or encourages a bigger deficit; the floor and the BMI guard can only raise the target.
- Health Connect activity never feeds this function (D-015).
- No target history (D-030). The target is derived on read from the profile and the latest weight entry, so it is never stale when a birthday passes or the timezone changes (D-037).
- "Latest weight entry" = highest `measured_at` (user-chosen time, backdating allowed); ties broken by `created_at`.
- UI shows "Estimates, not medical advice" near targets.

**Unit tests** (hand-computed):
- Male 30y, 175 cm, 75 kg, moderate, maintain: BMR 1698.75, TDEE 2633.0625, kcal 2630, protein 135.
- Female 25y, 160 cm, 50 kg, sedentary, lose: BMR 1214, TDEE 1456.8, raw 956.8, floor 1200, `floorApplied` true, protein 90.
- Gain adds 250. Male case below 1500 triggers the male floor. Exactly-at-floor raw does not set `floorApplied`.
- Birthday boundary (day before / day of), Feb 29 birthday on Feb 28 and Mar 1 in a non-leap year.
- Rounding ties: 2635 -> 2640, 2634.9999999 -> 2630, protein 132.5 -> 135, 250 cap with 300 kg.
- BMI under 18.5 with `lose` -> maintain adjustment and `adjustmentOverridden`.
- Each validation bound (just inside, just outside), NaN, future birth date. Age tests use the constant, not a literal 18.

## Streaks and freezes (Phase 6, D-098, D-101, D-102): pure function `replayStreak`
**Inputs:** `logDays` (from `log_days()`), `freezeEarned` (for each quest with `reward = 'freeze'` and `completed_on` set: `max(completed_on, local day of created_at)`, so a freeze never exists before its quest did), `today` (profile time zone). Log days after `today` are ignored.
Walk every day from the first log day to `today`, with `streak = 0`, `held = 0`:
1. Logged that day: `streak += 1`.
2. Not logged and the day is `today`: nothing (today can still be logged; the streak shown is yesterday's).
3. Not logged, earlier day, `streak > 0` and `held > 0`: `held -= 1`, the day is recorded as frozen; the streak continues but does not grow.
4. Otherwise: `streak = 0`.
5. Then add the freezes earned that day: `held = min(2, held + earned)`. A freeze earned on a day can save the next day, not the same day.
**Output:** `current`, `best` (highest `streak` reached), `held`, `frozenDays`. A missed day with no streak never spends a freeze. Backdating or deleting a log changes the replay. Changing the profile time zone re-reads past days in the new zone (accepted).
**Freeze message:** Home shows "A freeze kept your 12-day streak going on Tuesday." once, only for the newest frozen day, only if it is inside the current streak, within the last 7 days and newer than the date stored on the phone for this user; N = the current streak. The date is stored even when nothing is shown, so a reinstall never replays old freezes.

## Weekly quests (Phase 6, D-100, D-102)
The quest week is Monday-Sunday in the profile time zone. "Last week" is always the Monday-Sunday before the quest week, even when quests appear mid-week. Targets are the app's current ones (`calculateTargets`, D-030), sent to the function; without targets the protein, water and calories quests are not offered.

**Per day** (from `day_totals`): logged, trained, protein hit (`protein_g >= target`), water hit (`water_ml >= target`), slept 7 h (`sleep_min >= 420`), calories in range (`meals > 0` and `0.9 x target <= kcal <= 1.1 x target`, D-099), weighed, cardio km, steps.

**Candidates** (computed by `weekly-quests`; `last` is rounded half up):
| kind | title the app shows | last | target N |
|---|---|---|---|
| log | Log something on N days | days logged | `clamp(last + 1, 2, 7)` |
| train | Train on N days | days trained | same |
| protein | Hit your protein on N days | days hit | same |
| water | Hit your water on N days | days hit | same |
| sleep | Sleep 7 h or more on N nights | nights | same |
| calories | Keep calories within 10% on N days | days in range | same |
| weight | Log your weight on N days | days weighed | `clamp(last + 1, 2, 3)` (user, D-102: never asks for daily weighing) |
| cardio | Cover N km of cardio | km | `base` = last week's unrounded km, else the total of the 3 weeks before it / 3; offered only when `base > 0`; `N = clamp(ceil(base x 1.1 - 1e-9), 1, 500)` (10 km gives 11) |
| steps | Average N steps a day | average over last week's days with steps, capped at 100000 | `clamp(ceil(last x 1.05 / 500) x 500, 1000, 50000)`; offered only when last week has steps on at least 4 days |
Days, not workouts or entries, so splitting one session in two never counts twice. Nothing rewards eating less: the calorie quest counts days inside a band either way, and no quest is about a deficit or body weight going down.

**Progress** counts the whole quest week, including days before the quests appeared. Day kinds: days that qualify; **calories counts only days before today**, so a day that passes 90% at lunch and ends at 130% never counts (a finished day is judged; Sunday is judged on Monday). Cardio: km so far, done at `km >= N - 1e-9`. Steps: done when the week's step total `>= 7 x N`; the card shows the total divided by the days of the week so far (7 once it has ended). **Completed on** = the first day the running count reaches the target. On every load the app checks every open quest from the last 5 weeks (the `day_totals` window), so late logs and an offline week still count, and writes `completed_on` once (the database refuses to move or clear it). A toast shows only when that write returned the row.

**Reward per quest** (set by the function at insert): the quest with the biggest step-up `target / max(base, 1)` gives a freeze (`base` = `last`, or the cardio base above; ties: lower slot). Each other quest gives its kind's quest badge if not yet earned, else a freeze.

## Badges (Phase 6, D-100, D-102): 28 keys, deterministic rules
Checked by the app on every load; a newly met rule inserts the badge (`earned_on` = today, insert ignores duplicates). A rule is only checked while its badge is unearned. Order = the catalogue order below (families: consistency, workouts, strength, running, full weeks, quests).
| key | name | mark | how to earn (sheet copy) | rule |
|---|---|---|---|---|
| first_log | First log | 1st | Log anything for the first time. | any log day |
| streak_7 | 7-day streak | 7d | Reach a 7-day streak. | `best >= 7` |
| streak_30 | 30-day streak | 30d | Reach a 30-day streak. | `best >= 30` |
| streak_100 | 100-day streak | 100d | Reach a 100-day streak. | `best >= 100` |
| first_workout | First workout | W | Log your first workout. | workout count >= 1 (D-094) |
| workouts_10 / _50 / _100 | 10 / 50 / 100 workouts | 10× / 50× / 100× | Log 10 (50, 100) workouts in total. | count >= n |
| first_pr | First PR | PR | Set your first personal record. | PR count >= 1 |
| prs_10 | 10 PRs | 10PR | Set 10 personal records. | PR count >= 10 |
| bw_bench | Bodyweight bench | BW | Bench press your body weight or more. | a `bench press` set (1+ reps) at or above the highest weight entry with `measured_at` in [performed_at - 30 days, performed_at] (user, D-102); no entry in that window = not earned by that workout |
| first_5k | First 5K | 5K | Run 5 km in one go. | longest run >= 5 km |
| first_10k | First 10K | 10K | Run 10 km in one go. | longest run >= 10 km |
| run_100 | 100 km total | 100K | Run 100 km in total. | run distance total >= 100 |
| protein_week | Protein week | P7 | Hit your protein target every day, Mon-Sun. | all 7 days of a week in the 5-week window |
| water_week | Water week | H7 | Hit your water target every day, Mon-Sun. | same |
| sleep_week | Sleep week | Z7 | Sleep 7 h or more every night, Mon-Sun. | same |
| first_quest | First quest | Q | Finish any weekly quest. | any completed quest |
| perfect_week | Perfect week | 3/3 | Finish all 3 quests in one week. | 3 completed in one week |
| q_log, q_train, q_protein, q_water, q_sleep, q_calories, q_weight, q_cardio, q_steps | Logging, Training, Protein, Water, Sleep, Calorie, Weigh-in, Cardio, Step quest | LOG, TR, PROT, H2O, ZZ, ±10, KG, KM, STEP | Finish a <kind> quest that offers this badge. | a completed quest of that kind with reward `badge` |
"Week" badges mean 7 full days; "quest" badges are quest rewards. Suffixes keep marks apart (`100d` days, `100×` workouts, `100K` km).
**PR count and running stats** are a fold of the existing D-066 functions over the whole workout history in date order (`performed_at`, then `created_at`): each workout's `newPrs(fresh, liftsBefore, runsBefore)` adds its length, then its entries join the bests. Longest run, run total and bench come from the same pass (run = cardio `run`, D-066). The history is fetched in pages of 1000 entries, only while one of these six badges is unearned, and again only when the workout count changes.
**All completed quests** are loaded (at most 3 a week), so `first_quest`, `perfect_week` and `q_*` can always be re-derived if an earlier award write failed.

## Progress (Phase 7, D-017, D-099, D-104, D-105)
**Periods** (profile time zone, `today` included): Week = this Monday..today; Month = 1st of this month..today; 3M = 1st of the month 2 months back..today; 6M = 1st of the month 5 months back..today; Year = 1 Jan..today. **Comparison period** starts where the previous period starts (last week's Monday; the 1st of last month; the 1st of the month 3 / 6 months before the 3M / 6M start; 1 Jan last year) and takes the same number of days, but never runs past the day before the current period starts (31 March vs February: 1-28 Feb). Cases shared by the Dart and Deno tests: `supabase/functions/progress_cases.json`.
**Finished days**: days before today. Today is half-logged, so kcal and protein averages and calorie-range days use finished days only, in both periods.
**Workouts:** sum of `workouts` over the period. **Bars** ("Workouts per day / week / month"): Week = one bar per day Mon-Sun (future days empty); Month = per Monday-Sunday week overlapping the month, counted inside the month only (W1..W5, W6 when the month spans 6 weeks); 3M / 6M / Year = per calendar month.
**Tiles** (changes shown as plain numbers, no colour for "better" or "worse"; the change is hidden when the comparison period has no logged day):
- Running = sum of `run_km` (1 decimal); change in km.
- Avg protein = mean `protein_g` over finished days with at least one meal; caption "n of m days" = days with meals of the finished days in the period (D-099, D-108); change in g. "—" with no such days.
- Avg sleep = mean `sleep_min` over days with a saved night; caption "n nights"; shown as "6h 50m"; change in minutes.
- Weight = the latest entry inside the period; change = it minus the latest entry before the period (or the period's first entry when there is none before); hidden without a second entry; shown as "−0.2 kg" / "+0.2 kg" / "no change", never as praise or warning. "—" without entries in the period.
**Target hits** (Food screen and AI summary, D-099): protein hit `>= target`; water hit `>= target`; sleep `>= 420 min`; calories in range `0.9..1.1 x target` on finished days with meals.
**Workout grid** (D-095, D-104, D-106, D-107): a day is filled when `trained` (at least one saved workout that local day). Data: from the earlier of 1 Jan and the 6M period's first month, to today, cut from the one Progress load (`progressDaysProvider`, which also covers every range and its comparison). Views: this-week strip (Mon-Sun, header); Week shows no card (D-106); otherwise month calendars (Monday-first rows) for `gridMonths(range)`: Month = this month (large), 3M/6M = the period's months, Year = Jan-Dec (small, three to a row, future days faint). The count covers the shown months up to today. Counts: "9 workout days" in the view.
**Food over time** buckets as the workout bars; per bucket, over finished days with meals: average kcal, average protein and the number of meals.
**Personal records**: lifts = `liftBests` over all workouts (D-066), one row per exercise (names grouped by `exerciseKey`: lowercase, trimmed, last word singular, D-109), heaviest first; runs = longest run, best 5K and best 10K from `RunBests.from` over all workouts.
