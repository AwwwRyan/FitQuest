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

### Phase 4b (logging redesign, built, awaiting phone check)
- Log workout: pick exercises (default, no AI) or describe it; Today card from the weekly plan; session cards with reps/kg steppers and "Last time"; multi-select exercise picker with search, groups and custom exercises; pinned save bar; mic button bottom right with dictation that continues across pauses until Stop; discard confirm.
- Weekly plan screen (`/plan`) with four built-in plans and an editable week; Profile links to it. Migration `20261224010000_plan_days.sql`.
- Glass app-wide: new glass chips, icon buttons, FAB, cards, sheets, confirm dialogs and toasts replace every stock Material button, dialog, sheet and snackbar. Log food gets the hero header, glass actions and the mic button; Home rows are glass cards.
- Fixes: a new food item no longer shows "Enter a name" before typing; a failed delete on Home shows a message; long button labels ellipsize at large text sizes.
- Dictation no longer drops earlier words after a pause (D-074); "Repeat last workout" removed.
- Voice keeps workout and food words (D-076): best of the recogniser's guesses, sound-alike exercise fixes ("car prices" → calf raises), and an AI rule for misheard names. Back arrow top-left on Log food / Log workout / plan; Remove set next to Add set (D-077).
- Loaders (D-079): live checklist with progress and rotating phrases while the AI reads a meal or a workout; shimmer skeletons on Home Recent, the weekly plan and templates. Asking before saving with leftover described text (D-078).
- Fixed: Log workout's Today card no longer appears late (Home loads the plan in the background; a placeholder of the same height if it isn't ready). Fixed: an AI-read plural ("calf raises") now maps to the library name, so the plan, last-time history and records treat it as one exercise.
- Describe keeps every exercise the AI hears (D-080): numbers it can't read come back blank ("—", taken from last time when there is one) instead of failing the whole workout.
- Text AI (workouts, meal notes) runs on an OpenAI-compatible API with gpt-oss-20b when its key is set; meal photos stay on Gemini (D-081).
- Busy buttons say what they're doing ("Saving workout") with pulsing dots and a light sweep instead of a spinner (D-082). Workout reading: one entry per group of sets with a `sets` count, the app's exercise names in the prompt, and every mentioned exercise kept.
- AI fallback: text falls back to Gemini when the OpenAI-compatible provider is rate-limited or down; a clear "busy" message when both are (D-084). Prompt test bench in `supabase/evals/` (D-083).
- Exercise icons from the UIX Icons pack (MIT, SVG via `flutter_svg` 2.6.0, D-075), replacing the Material icons.
- Exercise icons by activity (D-073); exercise search matches word starts ("run" no longer finds Crunch); applying a ready plan shows "Setting up …" while it saves. Phone check of the weekly plan: apply Push / Pull / Legs, Today card, Start Legs with last-session prefill, Profile row, edit Sunday, back to rest day.
- Audit fixes: one glossy action per screen (Fill it in for me turns glass while the save bar shows); danger colour is now the `Q.danger` token; toast text uses the theme. New test: session steppers at 360 dp with a three-digit weight.

### Phase 4 (workouts, built, awaiting phone check)
- Log workout: type or speak, `parse-workout`, editable review grouped by exercise (edit, add, delete rows), Save workout, "New PR" message, templates (save/use/delete), Repeat last, Gym/Run chips, hand-entry fallback.
- Home Recent now mixes meals and workouts (newest first, 5), each deletable.
- Migration `20261224000000_workout_templates.sql`. Added `speech_to_text 7.5.0` and the RECORD_AUDIO permission. Tests: PR rules, validation, grouping (55 total).
- Phase 4 follow-up: keyboard Done key on text and number fields; Log workout restyled to match Log food (hero photo kept); template-name dialog owns its controller (fixes the "dependencies.isEmpty" crash on Save as template); "Save as template" now works for hand-entered workouts (text is built from the rows) and is hidden until the rows are valid.

### Phase 5 (in progress)
- Body screen: water (instant save + Undo), last night's sleep (Health Connect prefill, one-tap time grid), weight with a 6-week trend, Activity card. No Save button: sleep and weight save on their own 2 s after the last change or when leaving (D-097).
- Health Connect (`health` 13.3.2): connect, 30-day steps and active-kcal sync bound to the connecting account (D-092), "Add as workout" from today's sessions; Profile row with the status.
- Profile photo: private `avatars` bucket, camera or gallery, remove with a confirm; shown on Home, Profile and the edit form; swept on account deletion (deploy pending).
- Migration `20261225000000_phase5_body_avatar.sql`: `water_entries`, `sleep_entries`, `activity_days` (owner-only RLS), `workouts.source_id`, `profiles.avatar_updated_at`.
- Motion and interaction rules (D-093) applied on Body; Profile "workouts" stat counts all workouts (D-094); Progress workout grid planned for Phase 7 (D-095).
- Audit fixes (D-096): weight scale, contrast, TalkBack live errors, rested captions, Activity 0 state, longer toasts with TalkBack, `Q.white*` tint tokens app-wide, navy fade behind the status bar on every screen.
- Bugs fixed on the phone: sheets hidden under the floating nav bar (now on the root navigator), water toast delay, DST week grouping, Done on an unchanged time counted as an edit, Health Connect sync rerunning on every profile change.
- Tests: 103 passing (17 skipped), `dart analyze` clean.

### Pro promotion and fixes (2026-12-24, D-118)
- Free users see Pro on Home (hideable card), under the AI actions in Log food and Log workout, in the Progress summary slot once the free summary is used, and in a toast after each free AI log ("2 free AI meals left this week"). Price shown: "From ₹300 a month" from Play.
- Paywall gets the running hero photo. Profile/Settings rows: values and arrows aligned to the right edge.
- AI bench rerun (D-083): text meals 94%, workouts 89%, answered photos all pass.
- Review fixes (D-119): purchases re-checked each launch so none is refunded unconfirmed; delete-account cancels any Play subscription; free-try refund across midnight UTC; teaser hidden after subscribing; lapsed-subscription copy; whole-rupee per-month prices; Settings gets Send feedback (support email), progress on Sign out / Delete, and the shared back button.
- Phone test fixes: "Log it by hand" on the free-tries sheet now opens manual entry (the summary gets "Not now"); a meal typed by hand shows "Your meal" without Re-analyse; the faint line under photo headers is gone (the fade now reaches 1 dp past the edge).

### Phase 8b (built, not deployed, 2026-12-24)
- QuestFit Pro (D-116, D-117): migration `20261229000000_phase8b_pro.sql` (entitlements, weekly free tries per hashed Google account, `grant_pro`), Edge Function `verify-purchase`, Pro/free gate in every AI function (402 `pro_required`), `delete-account` cancels a Play renewal first.
- App: `/pro` paywall with Play's prices and renewal terms, Restore, Manage subscription; Settings "QuestFit Pro" row; "free AI tries used" sheet on Log food, Log workout and the AI summary. Packages `in_app_purchase` 3.3.2, `in_app_purchase_android` 0.5.5.
- Tests: Deno 43 (Play states, re-check, ownership, free/Pro gate), Flutter 167.

### Phase 8a (in progress, 2026-12-24)
- Reminders and home-screen widgets (D-115, D-123): 5 local reminders with times in Settings > Reminders, Android 13 permission, 7-day one-shots rebuilt on every change; widgets Quick log, Water, Today, Meals, Workout calendar (Glance); wheel time picker; skeletons for the Home streak and weekly quest; notification and widget taps open allow-listed screens after sign-in; sign-out clears both. Packages `flutter_local_notifications` 22.3.3, `home_widget` 0.11.0; core library desugaring and the Compose compiler plugin.
- Settings screen (D-114): Health Connect, time zone (use phone zone), What the AI sees, privacy and terms links, version, licences, sign out, delete. Profile keeps body, targets and training. Packages `url_launcher` 6.3.3 and `package_info_plus` 10.2.2.

### Before Phase 8 (2026-12-24)
- Exercise names that differ only by a plural are one lift (D-109); migration `20261228000000_exercise_name_key.sql` merges old rows (not pushed yet, SETUP.md 12).
- AI wording (D-110): zero-week quests get a fixed "A fresh start this week" reason, candidates carry their unit phrase, sleep goes to the summary as "7h 05m", no exclamation marks. Needs a function deploy.
- Food review (D-111): grams rescale from the hand-edited item, limits shown on each field, Re-analyse asks before replacing edits.
- Ponytail debt ledger for the whole repo in KNOWN_ISSUES; open PLAN items ticked.
- Back on a tab returns to Home; on Home a second Back closes the app (D-112). Tested on the phone.
- Toasts are solid with a lavender outline so they stand out from the page (D-113).
- Profile form: Save changes / Create profile no longer plays a late half-masked entrance when scrolled to; it is simply there.

### Phase 7 (in progress, 2026-12-23)
- Spec egm-reviewed; fixes and the Health Connect sleep answer in D-105.
- Migration `20261227000000_phase7_summaries.sql`: `summaries`, RLS on, written by the service role only.
- Edge Function `progress-summary`: numbers-only aggregate per period (no average calories, no steps), hash of the whole message for reuse, 3 insights. Shared period cases with the app. Deno tests (5).
- `weekly-quests`: step numbers no longer reach the AI (D-105).
- App: Progress screen (header week strip, range control, 4 tiles with changes, workout-days card in 3 views with Share as an image via `share_plus` 13.3.1, workouts bars, AI summary with the D-105 note, personal records) and Food over time screen (`/progress/food`). Progress refreshes after midnight on resume.
- Review fixes (/ponytail-review): range switches keep the last data on screen instead of a skeleton; the AI summary no longer uses a disposed widget's `ref`; PR records share gamification's cached history fold; summary date in the profile zone; handlers moved to `handler.ts` (clients and AI passed in) with handler tests.
- Audit fixes (impeccable): today's ring stays visible on a filled day (white on lavender); Share uses Android's share icon; personal records get Retry on a failed load.
- Phone-test fixes: Supabase's Dart `order()` sorts newest-first by default, so every "oldest first" query (weights, workout history, quests, meals, plan days) came back reversed; the Weight tile showed a different latest value per range and PR/badge rules walked history backwards. All `order()` calls now say `ascending: true`, with a test that fails on any call that doesn't. Home quest card no longer shows "Couldn't load" while the first weekly-quests call is still running (one shared generate job per week).
- Range switches on Progress were slow (3 `day_totals` calls and every weight on each tap, and the old range was dropped): Progress now loads every range's days once when it opens and each range is cut from that, so a tap makes no network call.
- Week no longer shows the Workout days card (it showed this month under a "this week" header); Month keeps the calendar (D-106).
- 3M, 6M and Year show small month calendars with month names instead of the 12-week and year dot grids; 3M and 6M no longer show the same thing (D-107).
- Dev: `supabase/dev/seed_dummy.sql` adds about 13 months of marked test history; `clear_dummy.sql` removes it (SETUP.md 11).
- Bars: a value just under the dashed target line was crossed by it; it is now written inside the top of its bar (navy on lavender).
- Progress tiles: one short line each and one "Changes vs …" note under them (D-108); the protein count now reads days with meals of the finished days (it read "n of n").
- Review fixes: Weight says what its change starts from; the note shows only with period comparisons; tiles' screen-reader labels carry the comparison; the order-direction test also catches double quotes.
- Tests: 154 passing (23 skipped), `dart analyze` clean; Deno 34 passing.

### Phase 6 (in progress, 2026-12-23)
- Spec for streaks, weekly quests and badges (D-100..D-103), egm-reviewed twice plus a badge design pass; review fixes in D-102.
- Migration `20261226000000_phase6_quests_badges.sql`: `quests` (insert by the function only; `completed_on` write-once), `badges` (sticky), quota kind `quests`, read-only `log_days`, `day_totals`, `qf_user_zone`. Grants start from `revoke all`.
- Edge Function `weekly-quests`: candidates from the user's own totals, AI picks 3 and writes the reason, random fallback with template reasons, rewards (1 freeze + 2 badges). Deno tests for the rules (12).
- App: streak replay with automatic freezes, quest progress and completion, PR/running fold over history, 28 badge rules, emblems in 6 shapes (D-103), Quests screen, Home streak chip and quest card, Profile streak and badge stats, one combined toast for new quests/badges/freezes.
- Tests: 23 rule tests, 7 Quests widget tests, a11y on the Quests screen with sample data.
