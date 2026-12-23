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
- [ ] Checked in the app, not on local Docker (user's choice): photo upload then analyze (Phase 3 screen), cross-user denial with a second account, delete-account on a throwaway account
- [ ] `/ponytail-debt`

## Phases 3-8
Checklists written at the start of each phase, per the table above.

## Status notes
- **Step 0:** done.
- **Phase 1b (profile screens):** built and checked on a device; waiting for the user's review before Phase 2.
- **Phase 1:** complete. Sign-in and profile save verified on a real device by the user. User did not like the sign-in screen's look (it is not in the approved spec, so it can change). Do not start Phase 2 until the user says so. Open: Q-017, Q-018.
