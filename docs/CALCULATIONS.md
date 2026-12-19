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
