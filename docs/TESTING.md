# Testing

Run before saying anything is done: `dart analyze` (must show no issues) and `flutter test`.

| File | What it covers |
|---|---|
| `test/targets_test.dart` | Target calculator: reference cases, floors, rounding ties, Feb 29, BMI guard, protein cap, every validation bound |
| `test/shell_test.dart` | Home shows the profile's target, bottom bar navigation and "+", profile form preview matches the calculator, form validation, quest reset countdown |
| `test/a11y_test.dart` | Android 48 dp tap-target and label guidelines on all 8 screens at 1.0x and 1.5x text size (also catches overflow) |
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
