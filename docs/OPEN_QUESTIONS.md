# Open Questions

Business-logic questions only. Each is asked in the phase shown. Answers move into DECISIONS.md.

## Phase 1
- ~~Q-001 Which weight feeds targets: latest entry or 7-day average?~~ **Answered -> D-026**
- ~~Q-002 Calorie safety floor value?~~ **Answered -> D-028**
- ~~Q-003 How are targets rounded (e.g. nearest 10 kcal / 5 g)?~~ **Answered -> D-029**
- ~~Q-004 Do past days use the target in effect that day, or today's target?~~ **Answered -> D-030**
- ~~Q-005 App id / package name (e.g. com.something.questfit) and final app name?~~ **Answered -> D-031 / D-032, app id still to confirm**
- ~~Q-006 Do you already have a Supabase project and Google Cloud project, or should SETUP.md walk through creating them?~~ **Answered -> D-033**

- ~~Q-017 Minimum age for the app? Provisionally 18 (calorie targets for minors are unsafe, and under-13 data has legal limits). Asked at the end of Phase 1.~~ **Answered -> D-045**
- ~~Q-018 Provisional rule: if BMI is under 18.5, the "lose" goal is treated as "maintain" (no deficit). Keep, change the threshold, or drop it? Asked at the end of Phase 1.~~ **Answered -> D-045**

## Phase 3
- Q-007 Delete the photo from storage when its meal is deleted? **Answered: Yes (D-065)**
- Q-008 Delete the uploaded photo if the review is discarded? **Answered: Yes (D-065)**
- Q-009 Gram-rescaling edge cases (zero grams, hand-edited fields, items added manually). **Answered: Flag the field, do not rescale (D-065)**

## Phase 4
- Q-010 How should exercise names be normalised? PRs by heaviest weight or estimated 1RM? **Answered: lowercase+trim; heaviest weight; run PRs prorated by pace (D-066); plurals merge (D-109)**

## Phase 5
- Saving on Body? **Answered: water instant, sleep + weight on Save check-in (D-087)**
- Which day does sleep count for? **Answered: the wake-up day (D-088)**
- Where does Health Connect activity show? **Answered: Activity card on Body (D-089)**
- Do Health Connect sessions become workouts? **Answered: "Add as workout" button (D-090)**

## Phase 6
- ~~Q-011 What counts as a log day for the streak?~~ **Answered: any log (D-098)**
- ~~Q-012 Do freezes apply automatically or does the user tap to use one?~~ **Answered: automatic (D-098)**
- ~~Q-013 How are fallback quests chosen?~~ **Answered: random from a fixed list of formats, numbers from the user's performance and goals (D-098)**

## Phase 7
- ~~Q-014 Are empty/partial days excluded from averages?~~ **Answered: left out, with the logged-day count shown (D-099)**
- ~~Q-015 What counts as hitting a target?~~ **Answered: reach it; calories within ±10% (D-099)**
- ~~Q-016 What tone should the AI summary use?~~ **Answered: friendly coach (D-099)**

## Phase 1b (profile screens)
- ~~Water target~~ Answered: 35 ml per kg, nearest 250 ml (D-057).
- ~~Does the + fan out or open Log workout?~~ Answered: keep the fan-out (D-085).
- ~~Avatar photo~~ Answered: uploadable and optional, first initial as fallback (D-086).

## Phase 8a
- Settings, reminders, widgets: which ones and when? **Answered: all four reminders, four widgets, four packages, build now (D-114)**
- ~~Which email should Settings > Send feedback (and AI-output reports) use? A support address, not a personal one.~~ **Answered -> D-119**
