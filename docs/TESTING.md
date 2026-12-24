# Testing

Run before saying anything is done: `dart analyze` (must show no issues) and `flutter test`.

| File | What it covers |
|---|---|
| `test/targets_test.dart` | Target calculator: reference cases, floors, rounding ties, Feb 29, BMI guard, protein cap, every validation bound |
| `test/shell_test.dart` | Home shows the profile's target, bottom bar navigation and "+", profile form preview matches the calculator, form validation, quest reset countdown |
| `test/a11y_test.dart` | Android 48 dp tap-target and label guidelines on all 8 screens at 1.0x and 1.5x text size (also catches overflow) |
| `test/quests/gamification_test.dart` | Streak replay and freezes, quest progress and completion day, PR/running fold, badge rules, catalogue |
| `test/quests/quests_screen_test.dart` | Toast text, quest card semantics, badge sheet, Retry state |
| `supabase/functions/quests_test.ts` | Quest candidates, AI reply validation, fallback, rewards, week start |
| `test/shots_test.dart` | Skipped unless `SHOTS=1`. Renders screens to `test/_shots/` for visual review (git-ignored) |

Providers are overridden in widget tests (no network). Not covered yet and needing a real project/device: Google sign-in, Supabase reads and writes, RLS behaviour. These are checked by hand using SETUP.md step 5.

Test files need UTF-8; if an editor script saves a file as cp1252 the analyzer reports the file as missing (this happened once, see CHANGELOG).

## Phase 2
- `npx deno test --allow-env supabase/functions`: reply validators (bounds, fences, bad kinds) and the Gemini request shape (mocked fetch).
- RLS and storage policies: see KNOWN_ISSUES (not yet exercised against a database).

## AI prompt test bench (D-083)
Runs every workout and meal case against the real models, with the deployed prompts, routing and validators, without deploying anything.
1. Create `supabase/evals/.env.local` (git-ignored) with `OPENAI_API_KEY`, `OPENAI_BASE_URL`, `OPENAI_WORKOUT_MODEL`, `OPENAI_MEAL_MODEL`, `GEMINI_API_KEY` (one `NAME=value` per line).
2. `node --experimental-strip-types supabase/evals/run.mts` (options: `--only workout|meal`, `--repeat 3`, `--grep w04`).
3. Read the summary; full outputs are in `supabase/evals/results/` (git-ignored).
Change a prompt only when the whole bench improves, then deploy once.

## Phase 5 tests (planned, D-091)
- Unit: sync writes only read values above 0 (revoked or failed read never overwrites); 30-day window in the profile zone; kcal never summed across sources; sleep date rule across midnight and DST, 16 h limit, nap excluded; session type mapping, metres to km, zero distance; 6-week weight bars and change; water segments.
- Widget (fake health + body repositories): each Health Connect state; water add + Undo, including a failure; check-in partial failure retries only the unsaved part; another account's user id never syncs; a11y at 1.0x and 1.5x.
- Database (manual SQL script, with the RLS check): cross-user denial on the three tables, `workouts.source_id` uniqueness, avatar path rule; account deletion removes the avatar.
- Built (2026-12-23): `test/body/body_test.dart` (10 domain tests, incl. activity rows never carry an unread column) and `test/body/body_screen_test.dart` (9 widget tests: connect, install, unsupported hidden, partial access, full access with nothing recorded shows 0 (D-096), weight autosaves once 2 s after the last tap, leaving the screen saves a pending weight at once (D-097), water add + Undo, failed water save); Body is also in `test/a11y_test.dart` at 1.0x and 1.5x. Not built yet: other-account sync guard.
- Phone check 2026-12-23 (manual): water + Undo, sleep errors, Save check-in, weight trend, Health Connect connect and step sync (phone sensor), avatar upload and remove, Profile workouts count. Not on a phone: "Add as workout" (no session source).

## Phase 8a: reminders and widgets (D-123)
- `test/reminders/reminders_test.dart`: 7-day plan (meals and check-in daily, workout on plan days, quests on Monday), today's skips and past times, no digits in any copy, settings JSON round trip, allow-listed pending routes.
- `test/reminders/widget_data_test.dart`: the widget data carries today, targets, streak, meals (newest first) and this month's workout days, never weight or calories.
- Phone, 2026-12-24: permission prompt on the first switch; a reminder set 3 minutes ahead fired on time; its tap opened Log food over Home; after a reboot (and unlock) the alarms were re-armed and the next one fired inside its inexact window (about 3 minutes late).
- Manual on the phone: turn a reminder on (Android 13 prompt), set it 2 minutes ahead, it fires and its tap opens the screen over Home; deny the permission and see the switches off with the Android settings row; reboot and a pending reminder still fires; sign out and nothing fires. Widgets: add all four, resize Quick log 1x1 to 5x3, log water and see Water and Today update, tap each widget (signed out too: sign in, then the screen opens). Meals lists today's meals; the calendar marks this month's workout days.

## Pro promotion (D-118)
- `test/pro/pro_promo_test.dart`: the AI note shows the free allowance and See QuestFit Pro only to signed-in free users; Pro users see the plain note; nothing is promoted while the status is unknown; the summary teaser hides its example from screen readers; the toast counts down ("2 … left", "1 … workout left", "last") and is silent for Pro.
- `pro_test.ts`: `takeQuota` gives a free user `free_left`; none left is 402.
- Manual after deploy: a free account sees the Home card (hide it: gone for 7 days), the notes, the toast after an AI meal, the teaser after the free summary; a Pro account (`grant_pro`) sees none of them.

## Phase 8b: QuestFit Pro (D-117)
- `supabase/functions/pro_test.ts`: subscription states (active, grace, canceled-before-expiry count; hold, pending, paused, expired don't), wrong product ignored; `isPro` skips Google for fresh rows, re-checks stale ones, ends refunded or gone (410) ones, keeps Pro through an outage; `verify-purchase` binds to the buyer, refuses another account's purchase and never moves a stored token, matches a Play-Store resubscribe by the replaced token, Google down = 503 with no writes.
- `handlers_test.ts`: free users use `take_free_quota`, get 402 `pro_required` without an AI call when none are left, refunds go to the free pool; free weekly quests never call the AI.
- `test/pro/pro_status_test.dart`: status from rows (grant, lapsed Play row still offers Manage, latest end wins); the free-tries sheet.
- Manual (SETUP.md 13 step 8): license-tester purchase, renewals, cancel, Restore on a second phone, delete account with an active subscription; `grant_pro` from the SQL editor; anon cannot call `grant_pro` (`select public.grant_pro(...)` with the publishable key via REST must fail).

## Before Phase 8 (D-109..D-111)
- `test/workout/exercise_key_test.dart`: plural cases (raises, ups, curls, flies, presses; tennis, pilates, aerobics, abs unchanged), every catalogue name is unchanged, keys are stable, fromJson / findExercise / toRow merge.
- `test/food/item_sheet_test.dart`: 150 g typed digit by digit scales once from the base; clearing grams restores; a 0 g item never rescales; 1500 g of a dense item shows "Max 5000" and disables Done.
- Deno: a zero week is sent as "none" and gets the template reason; "!" becomes "." in quest reasons and insights; `avg_sleep` is text.
- `test/shell_test.dart`: Back from Body opens Home, the first Back on Home shows the toast, the second closes the app.
- Manual after deploy: SETUP.md 12 step 4.

## Phase 7 tests
- Period and comparison cases in `supabase/functions/progress_cases.json`, run by both `test/progress/progress_test.dart` and `supabase/functions/progress_test.ts` (week on a Monday, 31 March vs February, 3M across a new year, leap year).
- Dart: 6-week month bars, food averages leave out today, weight change needs two entries, grid months per range (and the data reaching back far enough), month calendar rows, labels. Screen: change lines hidden against an empty previous period, AI button disabled with nothing logged, AI note, grid semantics label, food row navigation; a11y (tap targets, labels) on Progress and Food over time at 1x and 1.5x.
- Deno: aggregate leaves out today's food and never sends average calories or steps; weight change; 3-insight validation; local date by zone; `weekly-quests` never sends step numbers and always templates the steps reason.
- Handlers (`supabase/functions/handlers_test.ts`, fake clients in `fake_supabase.ts`): `progress-summary` reuses a saved summary without quota or AI, refuses `nothing_logged` before quota, refunds on provider failure (502) and rate limit (503), keeps the unit on bad output, 429 without AI when no quota is left; `weekly-quests` returns an existing week without quota or AI, refunds and falls back to 3 rule quests when the provider is down, refuses bad targets before any work.
- Screen: switching range keeps the last range on screen while the new one loads.
- `test/order_direction_test.dart`: every `.order()` call in `lib` states `ascending:` (postgrest-dart defaults to newest-first). Screen: protein count = days with meals of finished days; one "Changes vs last week" note, hidden when the previous period is empty; Weight "since <date>"; tile labels for screen readers include "vs last week". A bar value just under the target line is drawn inside the bar. Week shows no Workout days card; the month calendar label appears after switching to Month. `test/progress/progress_load_test.dart`: each range gets exactly its period's days from one load, switching ranges makes no call, each call stays under the 400-day cap. `test/quests/generate_race_test.dart`: a second load while weekly-quests is running waits for it instead of failing.
- Manual (after push and deploy): AI summary on the phone, second tap with unchanged data returns the saved summary without a quota unit, Share opens the share sheet with the image, RLS on `summaries` from a second account.

## Phase 6 test list (planned)
- Streak replay: empty; today unlogged; gap with 0, 1 and 2 freezes; two-day gap with 1 freeze; cap of 2; a freeze earned on the missed day does not save it; a freeze dated before its quest was created; log days after today ignored; best vs current.
- Candidates (Deno): all-zero week; last = 7; weight cap 3; no targets (protein, water, calories left out); cardio only 2-4 weeks ago; 10 km gives 11; steps on 3 vs 4 days; reward tie; badge already earned (badge row or a completed badge quest).
- Function (Deno, with fakes where possible): bad AI reply then fallback, provider down (refund), quota used up, existing week returned without AI, invalid targets.
- Progress: completedOn day; late Sunday log counted on Monday; calories 0.9 and 1.1 edges and today excluded; sleep 419/420 minutes; steps total vs 7 x N.
- Badges: each rule just below / at its threshold; PR fold against the `newPrs` fixtures (tie, first-ever, 0 kg, 5K proration); bench vs highest weight in 30 days; more than 2 new badges = one toast.
- Widgets: Quests screen loading, error with Retry, done card, badge sheet, semantics labels, 1.5x text; Home chip at 0 and N; Profile stats "—" on error.
- Manual (after the user pushes and deploys): RLS between two accounts (quests not updatable except `completed_on` once, badges not deletable), time-zone day boundary.
