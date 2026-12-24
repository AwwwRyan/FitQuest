# Plan

Stop after each phase; next phase starts only when the user says so. At the end of each phase: `dart analyze` + tests clean, docs updated, `/ponytail-debt` copied to KNOWN_ISSUES.md, status note below.

## Plugin use by phase
| Phase | dart-flutter | egm | ponytail | security-guidance | impeccable | unslop / design (review only) | other |
|---|---|---|---|---|---|---|---|
| 0 | - | - | on | - | - | - | claude-code-setup (once) |
| 1 Scaffold, auth, profile, theme, shell | yes | target calculator spec | debt | auth, secrets | `init`, then audit + critique | a11y + copy review | |
| 2 DB, RLS, storage, Edge Functions | Dart side only | schema, prompts, rate limits | debt | RLS, storage, functions, keys (critical) | - | - | |
| 3 Food logging + Home | yes | review flow, rescaling | debt | photo upload, signed URLs | audit + critique | review | |
| 4 Workouts | yes | parse output, PR detection | debt | input handling | audit + critique | review | |
| 5 Body + Health Connect | yes | sleep/Health Connect mapping | debt | permissions | audit + critique | review | |
| 6 Gamification | yes | streaks, freezes, quests, badges | debt | quest function | audit + critique | review | |
| 7 Progress | yes | aggregation, summary prompt | debt | summary function | audit + critique | review | |
| 8 Polish, Play Store | yes | - | debt | account deletion, data | audit + critique | accessibility-review, ux-copy | `legal:compliance-check` |

## Step 0
- [x] docs: DECISIONS, OPEN_QUESTIONS, PLAN, CHANGELOG
- [x] root CLAUDE.md
- [x] plugin check (see status note)
- [x] hook/automation suggestions proposed (not installed)
- [x] user answers Phase 1 questions (D-026 to D-033)
- [ ] user says go for Phase 1 (and confirms app id)

## Phase 1 - Scaffold, auth, profile and targets, theme, shell
- [x] Phase 1 questions answered
- [x] `/impeccable init` (PRODUCT.md at repo root: the plugin looks for it there)
- [x] Flutter project (Android, minSdk 26, id dev.aryansrivastava.questfit), pinned packages, folder structure
- [x] Theme: tokens, Space Grotesk + Inter bundled, assets registered
- [x] Target calculator (EGM-reviewed, 16 unit tests) + CALCULATIONS.md
- [x] Google sign-in -> Supabase `signInWithIdToken` (code); SETUP.md walkthrough
- [x] Profile form (first run + edit) with live targets; migration for profiles and weight_entries with RLS
- [x] App shell: bottom nav, raised "+", placeholder screens in final design
- [x] impeccable audit + critique, a11y tests (38 tests pass, analyzer clean)
- [x] `/ponytail-debt` -> KNOWN_ISSUES.md
- [x] Real-device run: Google sign-in, account creation, profile save and database rows confirmed by the user (2026-12-19)

## Phase 2 - DB, RLS, storage, Edge Functions
- [x] Provider, CLI route and limits decided (D-061)
- [x] Migration, functions, prompts, validators; Deno tests and type-check pass
- [x] Dart: delete-account wired to Profile
- [x] egm design review of schema, policies, functions (findings fixed; see KNOWN_ISSUES for what was accepted)
- [x] User ran SETUP section 7 (link, db push, Gemini secret, deploy); all three functions ACTIVE
- [x] Smoke test with a real key: parse-workout and analyze-meal (text) return valid data on a device
- [x] Checked in the app (user, 2026-12-23): photo upload then analyze; UTC-quota migration pushed and functions redeployed. Cross-user denial and delete-account still to be confirmed by the user
- [ ] `/ponytail-debt`

## Phase 3: food logging + Home
- [x] Q-007/008/009 answered (D-065); image_picker + flutter_image_compress approved and pinned
- [x] Domain (rescale, totals), repository, providers, Log food screen, Home totals + Recent with delete
- [x] `dart analyze` clean; `flutter test` 50 passed
- [x] Phone check by the user: photo upload then analyze, edit/rescale, save, Home totals, delete meal
- [ ] egm review of the review flow, impeccable audit/critique, `/ponytail-debt`

## Phase 4: workouts
- [x] Q-010 answered (D-066); speech_to_text approved by CLAUDE.md stack and pinned
- [x] Domain (validation, grouping, PR rules + tests), repository, templates migration, Log workout screen, Home Recent mix
- [x] `dart analyze` clean; `flutter test` 55 passed
- [x] User ran `supabase db push --remote` for the templates table
- [x] Phone check (driven over adb by Claude, 2026-12-24): text parse, edit sheet, add row, save, PR message, templates, Repeat last, hand entry, keyboard Done, Home Recent. Voice (microphone) still to be tried by the user
- [x] egm review (fixes applied), `/ponytail-debt`
- [x] impeccable audit of the workout screen (folded into Phase 4b)

## Phase 4b: logging redesign and glass everywhere (D-068..D-072)
- [x] Spec in DESIGN.md, egm review, review changes applied (D-072)
- [x] Glass kit: chip, icon button, mic FAB, glass card, sheet, confirm dialog, toast; every stock button/dialog/sheet/snackbar replaced
- [x] Exercise library, built-in plans, `plan_days` migration, plan repository, "last time" prefill
- [x] Log workout rewritten (Pick / Describe, Today card, steppers, picker sheet, save bar, mic FAB, discard confirm); `/plan` screen; Profile "Weekly plan" row
- [x] Log food: hero, glass actions, mic FAB, glass sheet, discard confirm; Home rows glass
- [x] Continuous dictation (shared `Dictation` helper)
- [x] `dart analyze` clean; `flutter test` 67 passed (new: exercise search, prefill, plan checks, stepper a11y at 1.5x, plan screen a11y)
- [x] User ran `npx supabase db push --remote` for `plan_days`
- [x] Phone check by Claude over adb (2026-12-23): picker, steppers, edit sheet, discard, save + toast, weekly plan, Today card, Start day, Profile row, day editor, rest day. Voice still to be tried by the user
- [x] impeccable audit + critique of Log workout, Weekly plan, Log food (14/20; one-glossy rule, danger token, toast type fixed; report in `.impeccable/audit/`); `/ponytail-debt` (KNOWN_ISSUES updated)

## Phase 5: Body + Health Connect (started 2026-12-23)
- [x] Phase 5 questions answered (D-087..D-090)
- [x] Spec in DATABASE / ARCHITECTURE / DESIGN
- [x] egm review of the spec (schema, Health Connect mapping, sleep), changes applied (D-091)
- [x] Migration: water_entries, sleep_entries, activity_days, avatars bucket + profiles.avatar_updated_at (pushed by the user 2026-12-23)
- [ ] delete-account empties avatars: code done, deploy pending (with tomorrow's single deploy)
- [x] `health` package pinned; MainActivity -> FlutterFragmentActivity; manifest permissions + rationale alias
- [x] Body screen: water (instant + Undo), sleep (HC prefill), weight trend, Activity card, Save check-in
- [x] Health Connect connect + sync (app open, pull-to-refresh, 30-day first sync); "Add as workout"
- [x] Avatar upload/remove on Profile + edit form
- [x] Home Today card shows water and sleep
- [x] Tests (sleep day rule, sync day range, water totals, a11y), `dart analyze` + `flutter test` clean
- [x] Phone check 2026-12-23: water + Undo, sleep errors and save, weight, Health Connect steps (phone sensor), avatar upload; fixed sheet hidden under the nav bar, water toast delay, DST week bug. Not checked on a phone: "Add as workout" (no session source; covered by widget tests), Remove photo (pending)
- [x] Profile workouts stat counts all workouts (D-094)
- [ ] impeccable audit + critique of Body; `/ponytail-debt`

## Pending before Phase 5 is closed
- [x] Avatar photo upload, optional, initial as fallback (D-086): private bucket + owner-only policy, egm review, removed on account deletion (deletion needs the delete-account deploy)
- [ ] Workout bench rerun on 20b with prompt fix 1, then one deploy by the user (functions + `OPENAI_MEAL_MODEL` = 120b) (D-083)

## Phase 6: streaks, quests, badges (started 2026-12-23)
- [x] Phase 6 questions answered (D-098, D-100)
- [x] Spec in DATABASE / CALCULATIONS / API / ARCHITECTURE / DESIGN (D-101)
- [x] egm review of the spec (2 rounds + badge design pass), changes applied (D-102)
- [x] Migration: quests, badges, quota kind, `log_days`, `day_totals`, `qf_user_zone` (written; user pushes)
- [x] `weekly-quests` Edge Function + candidate rules + Deno tests (written; user deploys)
- [x] Domain: streak replay, quest progress, badge rules, catalogue (unit tests)
- [x] Repository + `gamificationProvider`; shell toasts
- [x] Quests screen (emblems, D-103), Home streak chip + quest card + freeze toast, Profile stats
- [x] Phone check after the user pushes the migration and deploys `weekly-quests`
- [x] Tests, `dart analyze`, `flutter test`; impeccable audit + critique; `/ponytail-debt`

## Phase 7: Progress (started 2026-12-23)
- [x] Phase 7 questions answered (D-099, D-104)
- [x] Spec in DATABASE / CALCULATIONS / API / DESIGN / ARCHITECTURE
- [x] egm review of the spec, changes applied (D-105)
- [x] Migration: `summaries` (written; user pushes)
- [x] `progress-summary` Edge Function + period rules + Deno tests (written; user deploys)
- [x] Progress: periods, tiles (D-108), bars, PRs, workout grid (month calendars, D-106/D-107) + share (`share_plus`)
- [x] Food over time screen
- [x] Tests, analyze
- [x] impeccable audit + critique; `/ponytail-debt`
- [x] Phone check after the user pushes and deploys

## Phase 8
Checklists written at the start of each phase, per the table above.
- Phase 7 must include the workout day grid (four views, share as image with `share_plus`), D-095.

## Status notes
- **Step 0:** done.
- **Phase 1b (profile screens):** built and checked on a device; waiting for the user's review before Phase 2.
- **Phase 1:** complete. Sign-in and profile save verified on a real device by the user. User did not like the sign-in screen's look (it is not in the approved spec, so it can change). Do not start Phase 2 until the user says so. Open: Q-017, Q-018.
