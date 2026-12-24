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
- [x] user says go for Phase 1 (app id still a placeholder; confirm before Phase 8, see DECISIONS)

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
- [x] `/ponytail-debt` (whole-repo ledger 2026-12-24, KNOWN_ISSUES)

## Phase 3: food logging + Home
- [x] Q-007/008/009 answered (D-065); image_picker + flutter_image_compress approved and pinned
- [x] Domain (rescale, totals), repository, providers, Log food screen, Home totals + Recent with delete
- [x] `dart analyze` clean; `flutter test` 50 passed
- [x] Phone check by the user: photo upload then analyze, edit/rescale, save, Home totals, delete meal
- [x] egm review of the review flow (2026-12-24, D-111), impeccable audit/critique (Phase 4b), `/ponytail-debt` (2026-12-24 ledger)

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
- [x] impeccable audit + critique of Body (fixes in D-096); `/ponytail-debt` (2026-12-23, KNOWN_ISSUES)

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

## Phase 8a: Settings, reminders, widgets (D-114, D-115)
- [x] Spec and egm review (design, zoom-out, codebase), user answers
- [x] Settings screen: move Health Connect, time zone, sign out, delete; add privacy/terms/AI page, licences, version; drop Units; Send feedback row (D-119)
- [x] Pending route through splash and sign-in for notification and widget taps (D-123)
- [x] Reminders: 5 switches (D-123), per-user settings, 7-day one-shots, permission states, cleared on sign-out/delete; phone test incl. reboot
- [x] Widgets (Glance): Quick log 1x1-5x3, Water, Today, Meals, Workout calendar (D-123); data push; cleared on sign-out; phone test at several sizes
- [x] Tests (Flutter 180), impeccable audit/critique of Settings and widgets (17/20, 3 fixes), `/ponytail-debt`, docs

## Phase 8b: QuestFit Pro subscription (D-116), before 8a reminders and widgets
- [x] Spec + egm review, user answers (D-116, D-117)
- [x] Migration (entitlements, free-tier quota, grant function), `verify-purchase` function, quota gate in AI functions; Deno tests
- [x] App: purchase flow, paywall, Pro row in Settings, "free tries used" sheet, delete-account renewal cancel; tests
- [x] Pro promotion for free users (D-118): Home card, AI notes, Progress teaser, tries-left toast; paywall photo
- [x] Phone check after deploy (2026-12-24): free note, tries-left toasts, the 4th-try sheet, manual logging after the quota, the summary sheet and teaser, hiding the Home card. Fixes in CHANGELOG.
- [x] impeccable audit of Settings, paywall and promotion (17/20) and /ponytail-review of 8b; fixes in D-119
- [x] User: `npx supabase db push --remote` (refund fix migration) and redeploy `delete-account`
- [ ] User: Play Console product and base plans, service account secret, internal testing track; test purchase on the phone

## Road to launch (2026-12-24)
Who does what, in order. Phase 8a and 8b detail is in their sections above.

**1. Now (me):** ~~commit the 8b work~~ (370aeea); ~~security fixes D-121~~ (deployed); ~~wire release signing~~ (D-120); ~~policy pages and Play Console answers~~ (`docs/legal/`, D-122). Next: Phase 8a.
**2. You, in parallel:**
- [ ] Optional `grant_pro` for yourself (then I check: no promotion, Pro screen "Pro until …", teaser gone)
- [ ] SETUP 12 step 4 check: one "Calf raise" PR row; a quest with last week at 0 reads "A fresh start this week: …"
- [ ] Play Console (SETUP 13): upload key (backed up, out of the repo, SHA-1 on the Android OAuth client) → app + Internal testing, you as tester and license tester, package `dev.aryansrivastava.questfit` → `questfit_pro` with 4 base plans (₹300/₹799/₹1,399/₹2,499; $4.99/$12.99/$22.99/$39.99), grace period + account hold on → service account with Play access, JSON as `PLAY_SERVICE_ACCOUNT`, delete the local file → test purchase as license tester
**3. Phase 8a (me):** tap routing through splash/sign-in → 4 reminders + Settings Notifications → 4 widgets → clearing on sign-out/delete → phone tests (reboot, widget sizes) → docs and end-of-phase checks.
**4. Together, once Play works:** test purchase, restore at launch, delete account with a subscription.
**5. Before launch (you):**
- [ ] Paid, capped AI keys (Gemini free tier trains on inputs and caused the photo timeouts)
- [ ] Fill the `[brackets]` in `docs/legal/`, then host privacy, terms and delete-account at questfit.aryansrivastava.dev
- [ ] Play Console: data safety form, health apps declaration, account-deletion link (answers in `docs/legal/data-safety.md`)
- [x] SETUP 12b: redeploy the six functions; turn off Email, Phone and Anonymous sign-in providers (2026-12-24)
- [ ] GST/tax in the Play payments profile; subscription disclosures (compliance checklist)
- [ ] Run `clear_dummy.sql`
**Done:** deploy (secrets, migrations, 6 functions); support email (D-119); free-user phone test; design audit; code review and fixes.
**Deferred on purpose (KNOWN_ISSUES):** real-time Play notifications, pruning old free-try rows, switching plans in the app, a free-tries counter before use, the 4 remaining workout misreads.

## Status notes
- **Step 0:** done.
- **Phase 1b (profile screens):** built and checked on a device; waiting for the user's review before Phase 2.
- **Phase 1:** complete. Sign-in and profile save verified on a real device by the user. User did not like the sign-in screen's look (it is not in the approved spec, so it can change). Do not start Phase 2 until the user says so. Open: Q-017, Q-018.
