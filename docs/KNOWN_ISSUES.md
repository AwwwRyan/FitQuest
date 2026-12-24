# Known issues and deferred shortcuts

## Ponytail debt (end of Phase 1)
`/ponytail-debt` found 0 `shortcut:` markers in code, 0 without a trigger. The deferrals below are real but were not marked in code; they are listed here so they do not rot.

## Deferred on purpose
- **Tablets and landscape.** Layouts are phone-portrait first. Tablets get a stretched phone UI and a bottom bar instead of a rail (Material guidance). Trigger: before listing on tablets, or if testers use tablets. Cheap stop-gap: cap content width, or exclude tablets in Play Console.
- **Custom bottom bar, not Material NavigationBar.** Needed for the raised "+" (spec). Loses the built-in "Tab 1 of 4" semantics; selected state and labels are set manually. Trigger: accessibility review in Phase 8.
- **`profiles.updated_at` is set by the app,** not a database trigger. Trigger: Phase 2 schema review.
- **Placeholder screens have disabled buttons without explanations.** Body, Quests, Progress, Log workout and Log food are layout-only. Each is replaced in its own phase.
- **Quest reset countdown assumes a Monday 00:00 reset in the user's timezone** (D-006). Confirm when quests are built (Phase 6).
- **Single dark theme, no Material You dynamic colour** (spec D-020).
- **Google sign-in and Supabase calls are not covered by automated tests** (no project to test against yet). First real test is SETUP.md step 5. If Supabase reports a nonce error, log it here and revisit "Skip nonce checks".
- **`freezed` is a prerelease (4.0.0-dev.3).** The only freezed version compatible with the current `riverpod_generator` (analyzer 13+). Trigger: switch to the stable release as soon as freezed 4 is published; re-run build_runner.
- **Widget-test screenshots are not device screenshots** (no emulator run yet: the app needs Supabase config to get past "Setup needed"). Trigger: first emulator pass once SETUP.md is done.
- **Debug APK builds** (`flutter build apk --debug`, first build about 11 minutes). It has not been installed or launched on a device or emulator yet.
- **Terms and Privacy links on the welcome screen are not live** (D-048). Phase 8: host the pages, then open them with `url_launcher` (needs approval as a direct dependency).
- **Launcher icon not yet checked on a device.** Themed (monochrome) icon uses the coloured foreground layer; check on Android 13+.
- **Welcome photo crop** is tuned by eye against the mock (`alignment` in `sign_in_screen.dart`); adjust if it differs on your phone.
- **Animations are tested for behaviour only**, not for feel. Check timing on a real phone (fan-out, screen reveals, bars) and tell me what to speed up or tone down.
- **Glass blur cost on low-end Android is unmeasured.** Blur is on the nav, the round +, segmented controls and fan-out buttons. If a device janks, set `Q.glassBlur = false` (solid fallback). Check on a real budget phone.
- **Glass in widget-test renders is flat**: no photo behind it, and icon glyphs show as boxes. Check the blur and contrast on a device with a photo behind the nav.
- **Nav contrast over photos** relies on the D-056 fade; re-check when Progress (food photo card) and Quests get real content.
- **Buttons are not glass yet**: primary glossy pill, secondary glass pill, danger outline, glass chips and the round icon buttons from DESIGN_SPEC are still the old Material buttons. Not in this step.
- **Sign-in "Continue with Google"** is a custom white pill with Google's G. DESIGN_SPEC asks for Google's official button assets and branding rules; check them before Play Store.
- **Home**: avatar button is done (Phase 1b); the "Goal: maintain" label and quest card restyle from AthHome.dc.html are not.
- **Glass looks (soft/glossy) pill is fixed 42 dp high** inside a 50 dp track; labels at 1.5x text size were checked, 2x was not.
- **Profile photo not built.** Avatar is an initial only; upload, storage bucket and policy come with Phase 2 (D-058). The form's avatar has no + badge for the same reason.
- **Delete account and data is a stub** (snackbar). Real deletion needs a service-role Edge Function in Phase 2; the Play Store in-app deletion link in Phase 8.
- **Profile stat tiles are 0** until workouts, streaks and badges exist (Phases 4 and 6). Health Connect row and "Training since" line are omitted.
- **Time zone fix (D-059):** profiles saved as UTC stay UTC until the user saves Edit profile once.
- **Phase 1b glass buttons**: primary is glossy and secondary/danger exist as widgets, but the Log food, Log workout and sign-in buttons still use the older Material buttons.
- **Profile header photo** is `hero_overhead_press.jpg` chosen by eye (the mockup's image is not in the repo); no blur applied.
- **Phase 2: no global AI cost cap in the database.** Per-user limits only (D-019). Mitigation is the free tier itself (requests fail instead of billing) and, before launch, email confirmation or captcha on sign-up (SETUP section 7).
- **Phase 2: the AI quota resets at UTC midnight** (05:30 in India), not the user's midnight, because the time zone is user-editable (security review). Quotas are not a product day boundary.
- **Phase 2: deleting a meal does not delete its photo** (Q-007), and there is no per-user cap on stored photos beyond the 5 MB per file.
- **Phase 2: `delete-account` has no re-authentication**: a valid session can delete the account. Confirm dialog only.
- **Phase 2: RLS and storage policies are only partly exercised.** Both migrations applied cleanly on a fresh local database and the quota function worked on the hosted project. Not yet tried: cross-user denial (needs a second account), the photo path (upload then analyze; comes with the Phase 3 screens) and delete-account (use a throwaway account, never the main one). The user chose to test these in the app, not on a local Docker stack.
- **Gemini free tier uses submitted content to improve Google's products (D-063).** Meal photos and notes, and workout text, go to Google. The Phase 8 privacy policy and data-safety form must say so; the paid tier turns this off.
- **Text AI goes to the OpenAI-compatible host the user configured (D-081).** Workout text and meal notes are sent there. The Phase 8 privacy policy and data-safety form must name it and its data-use terms.
- **The default meal model is a Gemini preview model** (`gemini-3-flash-preview`); preview models can be retired. Both defaults answered correctly on a real call (2026-12-23). If one stops working, set `MEAL_MODEL` / `WORKOUT_MODEL`.

## Phase 3 shortcuts
- Meal save is not one transaction (upsert meal + replace items, so a retry after a half-failed save is safe). Move to an RPC if it ever matters.
- Home "kcal left" clamps at 0 and shows no "over target" state.
- No widget test for the review flow with a fake repository yet; the flow was checked on the phone.
- Recent meals shows the last 5 only; no history screen yet.
- Review fixes applied (2026-12-23): save re-entry guard, photo kept when leaving mid-save, upsert-based retry, orphan photo cleanup when switching to text or leaving mid-upload.
- Accepted, not fixed: a photo delete that fails (offline) or is cut short by a process kill leaves an orphan file; `eatenAt` is the save time in device time, not the profile zone; `todayMeals` does not roll over at midnight until something invalidates it; AI items with 0 grams never rescale; totals tiles may wrap at large font scale; no unsaved-edits prompt on back.
- Security review follow-up (Phase 3): photo cleanup no longer uses `ref` after unmount (repo, uid and path captured in initState; `_remote` tracks the storage object separately from the analysed photo; a failed save after leaving deletes the photo). Still open: a server-side sweep of `meal-photos` objects with no meals row, and a widget test for the upload-then-leave cleanup.

## Phase 4 shortcuts
- PR detection reads the last 500 run entries and one query per lift; move to a SQL view if it gets slow.
- Workout save is not one transaction (upsert + replace entries, retry-safe). Move to an RPC if a half-saved workout is ever seen.
- Exercise names are lowercase+trim only: "bench" and "bench press" are separate lifts (user's choice, D-066).
- Gym/Run chips only add a word; no per-type "repeat last gym day" yet.
- Voice depends on the phone's speech service; there is no offline fallback beyond typing.
- No widget test for the workout review flow yet.
- Phase 4 review fixes applied: PR query ignores the workout's own rows on retry, run history ordered by distance, km/minutes shown to 2 decimals (no silent rewrite), PR compare uses stored precision, title capped at 80, mic stops before other actions, template delete guarded.
- Accepted: run PRs match the exercise name "run" exactly ("running" is a separate lift); a cardio distance of 0 is rejected though the table allows it.

## Phase 4b shortcuts
- "Last time" uses the last 30 workouts; an exercise last done before that starts from the default set. Add a per-exercise query if users train an exercise less than once a month.
- Home "kcal left" never shows a negative or "over" number (clamped at 0). Add a neutral over state only if asked for; it must not shame (product rules).
- AI calls are Gemini only (D-063, `_shared/ai.ts`). Add an adapter there if the provider changes.
- A custom exercise in a plan day is always strength (names only in `plan_days`).
- Dictation restarts the phone's recogniser after each pause; some phones play the start beep each time. Capped at 2 minutes; the phone's speech service must be installed.
- The exercise library is a fixed list in the app (38 exercises); no aliases ("bench" and "bench press" stay separate, D-066).
- Plan days have no target sets/reps; sets come from the last session.
- Changing a stepper re-renders the whole session list (fine for a normal workout; revisit if sessions get very long).
- **AI rate limits are shared by all users (D-084).** Free tiers: about 10 requests a minute on the gpt-oss host, low limits on Gemini; a busy minute shows "Try again in a minute". The gpt-oss free tier also caps at **100 requests a day** for the whole app, and Gemini's free daily cap ran out in the first bench run (2026-12-23), so on free tiers the app would stop reading workouts and meals after about 100 logs a day across all users. Phase 8: move both keys to paid tiers and set spending caps.

## Phase 5 shortcuts
`/ponytail-debt` (2026-12-23): 5 `shortcut:` markers in code, all with a trigger, all already listed above (Phases 3-4b). Phase 5 added none in code; its deferrals are listed here.
- Health Connect's permission-rationale screen opens the app normally (no dedicated "What QuestFit reads" page yet; the Activity card text explains). Needed for the Play Health declaration in Phase 8.
- Health Connect sync reads one day per call for 30 days on first sync (about 60 calls); fine on a phone, revisit if a sync ever feels slow.
- "Add as workout" was not checked on a phone (no app on the test phone records sessions); widget tests cover it.
- Weight autosave (D-097) stores a new row for every settled change; a mistaken value stays as an older row (the trend uses each week's latest). Add "delete today's entry" if it causes confusion.
- `Q.white*` tokens cover fixed tints; computed tints (glass fill strength, the shimmer gradient) still build `Colors.white` with a variable alpha on purpose.
- The `delete-account` change that also empties the avatars bucket is not deployed yet (pending the user's single deploy, D-083).
- `GlassChip` labels are one line with an ellipsis; a very long label is cut, not wrapped.

## Phase 6 shortcuts
- Quest completions and badges are written by the app. A user can mark their own quests done or insert badges through the API; harmless while data is private, but must move server-side before friends, leaderboards or shared badges (D-101).
- Past quest progress uses current targets (no target history, D-030).
- Changing the profile time zone re-reads past log days in the new zone, which can change the streak.

## Phase 7 shortcuts
- Progress reads up to two years of `day_totals` (2 calls) and all weight entries when it opens, so range switches are instant. Fine for one person's data; read weights by date range if that list gets long.
- The AI summary's calorie and protein hits use today's targets for the whole period (as in Phase 6).
- Exercise names merge only plurals (D-109): "push ups" and "push-up", or "db press" and "dumbbell press", are still two lifts. Needs a synonym list if it bites.
- The quest reason allows 120 characters while the prompt asks for under 90; the card wraps to 2 lines at most at 1x. A cardio quest with 0.4 km last week shows "none" (rounded).
- The small month calendars (3M, 6M, Year) use dots of about 9 dp: readable as a pattern, not tappable per day (no per-day action exists).

## Ponytail debt ledger (2026-12-24, whole repo)
`/ponytail-debt`: 7 `shortcut:` markers, all with a trigger, all listed in the phase sections above (food and workout saves not one transaction; Home kcal never negative; Progress reads every weight; the app writes its own completions and badges; PR check reads 500 runs and one query per lift; "last time" looks at 30 workouts). Covers Phases 2-7.

## Phase 8b (QuestFit Pro)
- No Play real-time notifications: a refund or lapse ends Pro at the next AI call after a day at most (re-check after 24 h). Trigger: add a `play-notifications` function if refunds matter.
- `free_ai_usage` rows are never pruned (one per account, day and kind used). Trigger: prune rows older than 7 days if the table grows past ~1M rows.
- Delete account cancels the Play renewal only when the stored row says it auto-renews; a renewal re-enabled in Play since the last check can be missed (the row is re-checked daily).
- No in-app plan switching: subscribers change plans in Google Play.
- Free tries left are shown only after an AI log (toast), not before. Trigger: a `free_left` read endpoint if users ask.
- The Home card's "Hide for a week" is stored per device, not per account.
- Until `FREE_TRIES_KEY` is set, free users' AI calls fail with a server error (SETUP.md 13).

## Phase 8a (reminders and widgets)
- Reminders are inexact (allowed while idle): they can arrive some minutes late, later on phones with strict battery saving. Exact alarms would need a Play-reviewed permission.
- Reminders cover 7 days from the last time the app was open (by design, D-115): someone who stops opening the app stops getting them.
- Widgets only change when the app pushes data (after a log or on open); a widget's numbers can't move while the app is closed. After midnight they say "Open QuestFit to update" until the app is opened.
- Widgets use the system font, not Inter (Glance can't load app fonts).
- `flutter_local_notifications` is pinned at 22.3.3 (D-123): move to 23.x with the AGP 9.1 / compileSdk 37 upgrade.
- `/ponytail-debt` (2026-12-24): still 7 markers, all with a trigger; Phase 8a added none.
