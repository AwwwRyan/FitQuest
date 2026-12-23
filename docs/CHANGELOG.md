# Changelog

## Unreleased
### Step 0
- Added docs: DECISIONS, OPEN_QUESTIONS, PLAN, CHANGELOG.
- Replaced placeholder `claude.md` with a real root `CLAUDE.md`.
- Logged Phase 1 answers: D-026 to D-033 (latest-weight targets, free weight logging, sex-based floor, rounding, no target history, app name, provisional app id, SETUP walkthrough). D-014 weight rule superseded by D-027.

### Phase 1
- Flutter Android project (`dev.aryansrivastava.questfit`, minSdk 26, internet permission, no backup, predictive back, navy launch background).
- Theme and tokens, bundled Space Grotesk and Inter, shared widgets.
- Target calculator + tests; profile form with live preview; `profiles` and `weight_entries` migration with RLS.
- Google sign-in, Supabase session, go_router redirects, app shell, 8 screens.
- Tests: 38 passing (calculator, shell, form, accessibility at 1.0x and 1.5x). `dart analyze` clean.
- Fixed from audit: sign-in screen on short/landscape screens, bottom insets, segment-bar semantics, Progress tile surface, full-width AI button, badge row overflow.
- Fixed: a script saved one file as cp1252, which made the analyzer report it missing; re-encoded to UTF-8.
- Docs added: SETUP, DESIGN, ARCHITECTURE, DATABASE, CALCULATIONS, TESTING, KNOWN_ISSUES. D-034 to D-044.
- Copy fixes from UX review: profile intro, floor and low-weight notes, quests empty state, sign-in tagline. Debug APK builds successfully.
- Config values are now defaults in `env.dart`, so plain `flutter run` works (D-046, supersedes D-005).
- Verified on a real Android device: Google sign-in, account creation, profile save, rows in `profiles` and `weight_entries`.
- Welcome screen rebuilt from the user's mock; logo and adaptive launcher icon from the supplied icon pack; official Google G on the sign-in button (D-047, D-048).
- Splash screen until profile and weight load; welcome photo repositioned; + fans out Workout/Food; app-wide motion (D-049, D-050).
- Adopted DESIGN_SPEC: glass segmented control (soft/glossy), floating glass nav with sliding pill, glass radio list, glass text fields, name QuestFit (D-051 to D-056).

### Phase 1b (profile screens)
- Profile screen (`/profile`), Home avatar, restyled create/edit form (`/profile/edit`), `Avatar`, `GlossyButton`, `GlassButton` (D-058).
- Water target 35 ml per kg (D-057), shown on Home, Body, Profile and the form.
- Fixed time zone saved as UTC on Android (D-059).
- Tests: 46 passing (water rule, profile screen values, avatar opens Profile, profile screen tap-target and label guidelines). `dart analyze` clean. Checked on a real device.

### Phase 2 (backend, in progress)
- Migration `20261223000000`: meals, meal_items, workouts, workout_entries, ai_usage + `take_ai_quota`, private `meal-photos` bucket with per-user policies (D-062).
- Edge Functions `analyze-meal`, `parse-workout`, `delete-account`, shared auth, quota and Gemini client (D-060, D-061, D-063). API.md has the exact prompts.
- Profile "Delete account and data" now confirms and calls `delete-account`.

### Phase 3 (food logging + Home, built, awaiting phone check)
- Log food: photo (camera/gallery, JPEG) and/or note, upload, `analyze-meal`, editable review (edit sheet, add/delete items, totals), Re-analyse, Save meal, hand-entry fallback, friendly errors. Photo removed if the review is discarded (D-065).
- Home: kcal left, progress bar and protein from today's meals; Recent meals with delete (also deletes the photo).
- Added `image_picker 1.2.4`, `flutter_image_compress 2.5.1` (pinned). Tests: rescale, totals, uuid.
