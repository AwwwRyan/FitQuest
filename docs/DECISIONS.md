# Decisions

Tags: [USER] stated by the user, [DEFAULT] a default the user labelled as adjustable or Claude proposed, [CLAUDE-CODE] technical choice by Claude. Never delete an entry; mark changed ones **Superseded by D-xxx**.

## D-001 Platform: Android only, minSdk 26 [USER]
Reason: free app, Play Store later. Alternatives: iOS too. Trade-off: no iOS reach; Health Connect is Android-only anyway.

## D-002 App stack [USER]
Flutter; flutter_riverpod + riverpod_generator, go_router, freezed + json_serializable, fl_chart, image_picker, flutter_image_compress, speech_to_text, `health`. Pin versions. Feature-first folders `lib/features/<feature>/{data,domain,presentation}`, shared in `lib/core`.
Trade-off: codegen adds a build_runner step.

## D-003 Backend: Supabase [USER]
Postgres, Auth, Storage, Edge Functions (TypeScript/Deno). Migrations in repo. RLS on every table, users access only their own rows. Schema kept friendly to future social features (friends, leaderboards, group quests) [USER].

## D-004 Auth: native Google Sign-In + `signInWithIdToken` [USER]
Google Cloud and SHA-1 setup documented in SETUP.md.

## D-005 Config via `--dart-define` **Superseded by D-046** [USER]
Supabase URL and anon key only. No secrets in the app or repo.

## D-006 Timezone [USER]
Per-user IANA name on the profile, defaulting to device timezone. Day boundaries, streaks, Monday quest reset use it.

## D-007 No social features in v1 [USER]
Later phase. Schema stays friendly to it.

## D-008 Targets: Mifflin-St Jeor BMR x activity multiplier [USER]
Multipliers 1.2 / 1.375 / 1.55 / 1.725 / 1.9. Goal adjusts TDEE. Never below a safety floor (floor value open: see OPEN_QUESTIONS Q-002).

## D-009 Goal adjustment: -500 lose / 0 maintain / +250 gain kcal [DEFAULT]
Reason: common starting values. Adjustable.

## D-010 Protein target 1.8 g/kg [DEFAULT]
## D-011 Water goal 3 L default [USER]

## D-012 Food logging via `analyze-meal` Edge Function [USER]
Photo (camera/gallery) + optional note analysed together; text-only also works. Client compresses to 1280 px long edge, JPEG q80. Private `meal-photos` bucket, path `{user_id}/{meal_id}.jpg`, signed URLs. On failure keep photo, offer retry or manual entry. Model returns ONLY JSON `{items:[{name, quantity_description, grams, kcal, protein_g, carbs_g, fat_g, fiber_g, confidence}], assumptions}`; strip fences, parse, schema-check, retry once, then clear error. Review screen: all values editable, add/delete items, grams edit rescales nutrition proportionally unless hand-edited, "Estimates only" note. Per meal store AI provider, model, raw response. Exact prompt goes in API.md.

## D-013 Workout logging via `parse-workout` [USER]
Free text or on-device speech-to-text, same path. Output strength sets and cardio entries; user reviews, edits, saves. Chips: Repeat last [type] day, Templates, Gym, Run. Templates in v1. PRs automatic: best weight x reps per lift; best 5K, 10K, longest run (heaviest vs e1RM open: Q-010).

## D-014 Body tracking [USER] - weight part **Superseded by D-027**
Water (+250, +500, custom), sleep (bed/wake + 1-5 rested score, prefilled from Health Connect), weekly weight check-in with 6-week trend (superseded by D-027: weight can be entered any time).

## D-015 Health Connect read-only [USER]
Steps, active calories, exercise sessions, sleep. Sync on app open and pull-to-refresh; 30-day backfill on first connect. App works without it. Activity never changes calorie target.

## D-016 Gamification rules [USER]
No XP/levels/RPG stats. Streak = days in a row with at least one log; freezes earned as quest rewards, max 2 held. 3 weekly quests, AI-generated from previous 7 days, lazily on first open of a new week (no cron), stored, rule-based fallback, each with a one-line reason and reward (freeze or badge). Badges by deterministic rules, never AI. Nothing rewards eating less or a bigger deficit.

## D-017 Progress [USER]
Range tabs Week/Month/3M/6M/Year; tiles (running km, avg protein, avg sleep, weight change); workouts chart; PRs split Lifts/Runs; Food over time entry. AI summary only on tap, cached per user/range/period, aggregated data only, never photos.

## D-018 All AI through Edge Functions, provider from config [USER]
Claude/Gemini/OpenAI adapters. Cheap fast model for parse-workout and quests, vision model for meals. No API key on device.

## D-019 Rate limits per user per day: 30 meal analyses, 50 workout parses, 5 summaries [DEFAULT]
Friendly error at the limit.

## D-020 Design [USER]
Single dark theme; tokens: bg #0C134F, card #141C66, raised #1D267D, track/divider #26307F, purple #5C469C (gradients only), lavender #D4ADFC (primary, navy text on it), text #FFFFFF, secondary #B9B3E6 / #EDE0FF. Space Grotesk headings/numbers, Inter body. Radius 16-24, big buttons 56-64 px, gradient cards #5C469C to #1D267D ~135 deg. Photo overlays per spec. Bottom nav Home, Body, raised "+" (Log workout), Quests, Progress. Full screen spec in DESIGN.md.

## D-021 Accessibility [USER]
Contrast >= 4.5:1, touch targets >= 48 dp, semantic labels on icon-only buttons.

## D-022 Process [USER]
Phased delivery with stop after each phase; docs updated in the same step as code; questions asked in the stated phase.

## D-023 Plugin usage rules [USER]
Recorded in root CLAUDE.md. Approved design spec wins over impeccable/unslop/design suggestions. Plugin instructions conflicting with /docs: follow /docs and tell the user.

## D-024 Replaced template CLAUDE.md [CLAUDE-CODE]
The repo had a placeholder-filled `claude.md` (lowercase, unfilled "[skill or plugin name]" lines). Renamed to `CLAUDE.md` and rewritten; its "check .claude/skills, agents, plugins; follow /docs on conflict" rule is kept in spirit. Alternative: keep the file and append. Trade-off: the placeholder lines had no content worth keeping.

## D-025 Docs scope in Step 0 [CLAUDE-CODE]
Only DECISIONS, OPEN_QUESTIONS, PLAN, CHANGELOG created now. ARCHITECTURE, DATABASE, API, DESIGN, CALCULATIONS, TESTING, SETUP, KNOWN_ISSUES are created in the phase that first has content for them (Phase 1 for SETUP, DESIGN, CALCULATIONS, TESTING, ARCHITECTURE; Phase 2 for DATABASE, API). Reason: avoids empty files that rot. Trade-off: slight deviation from "create all up front"; easy to reverse.

## D-026 Targets use the latest weight entry [USER]
Answer to Q-001. Targets are computed from the most recent weight entry (by entry timestamp). Alternative: 7-day average. Trade-off: one off-day weigh-in shifts targets slightly; accepted because the user logs weight freely (D-027) and wants it simple.

## D-027 Weight can be logged any time, any number of times [USER]
Replaces the weekly-check-in rule in D-014. No limit per day or week; the app just keeps the history. The 6-week trend on Body and the "weight change" tile on Progress read from all entries. Schema: one row per entry with a timestamp, no uniqueness constraint per day.

## D-028 Calorie safety floor is sex-based [USER]
Floor applies after the goal adjustment. Values: 1,500 kcal for male, 1,200 kcal for female [DEFAULT, my suggestion, the user said "sex based"; change in CALCULATIONS.md if wanted]. (The third-option clause was dropped, see D-036.)

## D-029 Rounding [USER, agreed to suggestion]
Calories to the nearest 10 kcal, protein to the nearest 5 g. Rounding is applied last, after the floor, so the result never drops under the floor (floor values are multiples of 10).

## D-030 No target history, no comparison framing [USER]
Answer to Q-004. Only the current target is stored (on the profile); past days are not re-judged against the target in effect then. The user reviews raw data and compares in Progress themselves. Product tone: no "you missed your target" shaming on past days. Consequence for Phase 6/7: "what counts as hitting a target" (Q-015) must be framed as neutral information, not a failure state. Trade-off: changing the profile changes how past days read if any screen shows them against a target; Phase 3/7 should show past days as plain numbers.

## D-031 App name is "Quest Fit" [USER]
Final display name.

## D-032 Application id `com.questfit.app` (provisional) **Superseded by D-034** [CLAUDE-CODE]
The user confirmed the name but did not give a package id. Used as a placeholder until confirmed. Permanent once published to Play Store; confirm before Phase 8. Alternative: an id under a domain/handle the user owns.

## D-033 SETUP.md walks through creating Supabase and Google Cloud projects [USER]
Answer to Q-006. Step-by-step, including SHA-1 for debug and release keys, OAuth consent screen, Android and Web client IDs, Supabase Google provider, and `--dart-define` values.

## D-034 Application id `dev.aryansrivastava.questfit` [USER]
Reverse of the user's domain aryansrivastava.dev. Permanent once published. Alternative: com.questfit.app (rejected: not owned).

## D-035 Privacy policy hosted at https://questfit.aryansrivastava.dev/privacy [USER]
Static page on a subdomain (Vercel or GitHub Pages, DNS record by the user). Policy text drafted by Claude in Phase 8 from actual data collection; `legal:compliance-check` output is a checklist, not legal advice.

## D-036 Sex is binary (male / female) in the profile [CLAUDE-CODE]
Mifflin-St Jeor has only two constants. The profile asks "Sex used for calorie formula" with those two options. Removes the "higher floor for other" clause from D-028. Alternative: add a third option with an averaged constant (rejected: no evidence base, more rules). Found by EGM review.

## D-037 Target calculator refinements from EGM review [CLAUDE-CODE]
Target is derived on read from profile + latest weight (not stored), refining D-030's "stored on the profile": it can never go stale on birthdays or timezone change. If a server function needs it later (Phase 2/6), recompute with the same formula there. Also: Feb 29 birthdays count on Mar 1; date-only inputs; half-up rounding with epsilon; protein capped at 250 g; BMI < 18.5 turns "lose" into "maintain" (confirmed, D-045); water is a constant outside the function. Full rules in CALCULATIONS.md.

## D-038 Phase 1 adds minimal `profiles` and `weight_entries` tables [CLAUDE-CODE]
Phase 2 owns migrations, but Phase 1 needs a saved profile and the latest weight (D-026, D-027). One migration with RLS now; Phase 2 reviews and extends it. Alternative: store locally until Phase 2 (rejected: throwaway code and a data move).

## D-039 Packages are added in the phase that uses them [CLAUDE-CODE]
Phase 1: flutter_riverpod, riverpod_annotation, go_router, freezed_annotation, json_annotation, supabase_flutter, google_sign_in, intl, timezone, flutter_timezone (dev: build_runner, riverpod_generator, freezed, json_serializable). fl_chart, image_picker, flutter_image_compress, speech_to_text, flutter_svg (D-075) and `health` arrive later. All versions pinned exactly in pubspec.yaml.

## D-040 Fonts bundled as assets, not fetched at runtime [CLAUDE-CODE]
Space Grotesk and Inter ship in the app (offline-safe, no network call from a health app, no extra dependency). Alternative: `google_fonts` package (rejected: runtime download, extra dependency). Both OFL licensed.

## D-041 Config keys and error colour [CLAUDE-CODE]
`--dart-define` names are SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY (Supabase renamed the anon key; a legacy anon key still works and the SDK rejects secret keys) and GOOGLE_WEB_CLIENT_ID (needed as `serverClientId` for native sign-in). D-005 said "anon key"; same value, new name. The spec has no error colour, so `#FFB4AB` is used for error text (readable on all surfaces); tell Claude if you want another.

## D-042 Native Google Sign-In via google_sign_in 7 `authenticate()` [CLAUDE-CODE]
The user's ID token goes to `signInWithIdToken(provider: google)`. Cancelling shows no error. Alternative: Supabase browser OAuth (rejected by D-004).

## D-043 Date of birth / sex / height live on `profiles`; weight only in `weight_entries` [CLAUDE-CODE]
The profile form writes a new weight entry only when the weight changed (D-027). Editing the profile never overwrites a past weight.

## D-044 Quest reset countdown [CLAUDE-CODE, provisional]
"Resets in N days" counts to the next Monday in the user's timezone; on Monday it shows 7 days. Revisit in Phase 6.

## D-045 Minimum age 18 and the low-BMI guard are kept [USER]
Answers Q-017 and Q-018. Age 18 to 100 is accepted. Below BMI 18.5 the "lose" goal is treated as "maintain" (D-037). No longer provisional.

## D-046 Config values are code defaults, overridable with `--dart-define` [USER]
The user wants plain `flutter run`. `Env` uses `String.fromEnvironment(name, defaultValue: ...)` with the development project's URL, publishable key and Google Web client ID. These are public values (RLS protects data); secrets (service_role/secret key, DB password, Google client secret, AI keys) never go in code. Alternatives: `--dart-define-from-file` (needs a flag), `flutter_dotenv` (new dependency, keys still in the bundle). Trade-off: switching to a production project later means overriding with `--dart-define` or changing the defaults.

## D-047 Welcome screen and logo from the user's mock and icon pack [USER]
The sign-in screen follows the supplied "Welcome + sign in" mock: logo lockup, headline "Say the workout. Snap the plate. Keep climbing.", sub-line, three static pills (Workouts, Food, Streaks), a white "Continue with Google" button with the official Google G, and a Terms / Privacy Policy line. The logo (three ascending bars) comes from `questfit-icon.zip`; originals are kept in `design/brand/` (not bundled), and the adaptive launcher icon uses its PNG layers. Replaces the sign-in layout I improvised in Phase 1.

## D-048 Terms and Privacy links are not live yet [CLAUDE-CODE]
Terms and the privacy policy do not exist until Phase 8. The two links are styled as in the mock but tapping shows "This page isn't available yet." Opening real pages needs `url_launcher` as a direct dependency (already present indirectly), which needs the user's approval. Trade-off: a dead-ended link for testers vs. omitting the line from the approved mock.

## D-049 The + fans out Workout and Food [USER]
Tapping the raised + dims and blurs the screen and fans two round buttons (Workout, Food) out of it; the + turns into a x. Tapping a button opens that screen, tapping the scrim, the x or Back closes it. Chosen by the user from four drafts (fan out, morph, sheet, stacked pills). Supersedes the spec line "raised + opens Log workout".

## D-050 Motion language [USER] [CLAUDE-CODE]
The user likes the fan-out and wants tasteful animation across the app. One curve (easeOutCubic), 120-800 ms, nothing loops. Built with Flutter's own animation widgets, no new dependency: staggered fade-and-lift when a screen loads (`Reveal`, `staggered`), counting numbers (`CountUp`), progress bars that fill and segment bars that fill one after another, press-scale on photo cards, rise-and-fade transition for screens opened from the + and the profile, logo fade on the splash. Every helper turns off when the system asks for reduced motion. Trade-off: a little more code in `core/widgets/motion.dart`; screens re-reveal only when first built, not on every tab switch.

## D-051 docs/design/DESIGN_SPEC.md is the source of truth for look and motion [USER]
The user added `docs/design/` (spec, mockup sources, screenshots). It overrides the Design section of the kickoff prompt: glass controls instead of solid ones, a floating nav, the name "QuestFit". Where the spec and a mockup disagree on a number, the mockup wins. Supersedes D-020 where they conflict (solid buttons, full-width nav bar with a raised +).

## D-052 Name is QuestFit [USER]
One word, capital Q and F, everywhere: app label (`AndroidManifest.xml`, `MaterialApp.title`), UI, pubspec description, README. Supersedes the "Quest Fit" display name (D-047 note).

## D-053 Shared glass widgets [USER]
`lib/core/widgets/glass.dart`: `GlassSurface` (white 8% fill, 18 px blur, 1 px white 18% rim, 1 px top highlight, outside-only shadow; one switch `Q.glassBlur` swaps blur for a solid #1D267D at 85%), `GlassSegmentedControl<T>` (looks `soft` and `glossy`), `GlassNavBar`, `GlassRadioTile`. Segmented controls: one highlight pill slides behind the options, 460 ms `Cubic(0.34, 1.45, 0.64, 1.0)`, label colour 220 ms easeOut, press squish kept, no cross-fade. Soft is used for Progress range and the profile (sex, goal); glossy for Log food. Nav: floating glass pill with four tabs (the active pill slides the same way, active icon scales 1.0 to 1.08) plus a separate 68 dp round glass "+". All durations are zero when `MediaQuery.disableAnimations` is true. Replaces Material `SegmentedButton`, `ChoiceChip` ranges and `RadioListTile` in the app.

## D-054 Activity level labels follow the mockup [USER]
Sedentary / Light / Moderate / Active / Very active with the mockup descriptions (supersedes the labels from the Phase 1 UX-copy pass). Profile titles: "Set up your profile" / "Edit profile"; buttons "Create profile" / "Save changes".

## D-055 The + keeps the fan-out [USER] (flagged)
DESIGN_SPEC says the round "+" opens Log workout. D-049 (the user's own later choice from four drafts) fans out Workout and Food instead. Kept, now anchored to the round + at the right edge (Food straight up, Workout up-left, labels above). Needs the user's confirmation that the fan-out stays.

## D-056 Navy fade behind the floating nav [CLAUDE-CODE]
Measured nav label contrast over a bright photo scrolling underneath: 2.8-3.5:1 at the brightest spots (median 6:1). Added a transparent-to-navy 90% fade behind the nav so labels stay readable. Does not change colours, fonts or layout of any screen.

## D-057 Water target is 35 ml per kg of body weight [USER]
Asked because no rule existed (mockups showed a fixed 3 L). User chose 35 ml per kg, rounded to the nearest 250 ml (75 kg gives 2.75 L, 72 kg gives 2.5 L). Same for every goal; never linked to calories. `Targets.waterMl`, shown on Home, Body, Profile and the form's targets card. Supersedes D-011's fixed 3 L for the target value. Alternatives: fixed 3 L, hide Water. Trade-off: it changes when weight changes, like protein.

## D-058 Phase 1b: Profile screen, Home avatar, restyled profile form [USER] [CLAUDE-CODE]
Brief: DESIGN_SPEC, Profile.dc.html, ProfileEdit.dc.html. `/profile` is now the read-only Profile screen (opened from a round avatar on Home, replacing the person icon); `/profile/edit` is the create/edit form. Profile: photo header, three stat tiles (0 until Phases 4 and 6), Body, Goals and targets and App sections, Sign out (moved here from the form), Delete account and data. Body/goal/activity rows open the edit form; derived targets and App rows do not. Avatar is the first initial only (user choice): photo upload needs a Storage bucket and policy, Phase 2. Delete account and data shows "isn't available yet": real deletion needs a service-role Edge Function (Phase 2) and the Play Store link (Phase 8). "Training since ..." line from the mockup is left out (no stored start date); Health Connect row is left out until Phase 5. Form: labels above pill fields, unit suffixes, DD / MM / YYYY, sex note, glossy "Create profile" / "Save changes", three-tile targets card with the water tile. New shared widgets in glass.dart: `Avatar`, `GlossyButton`, `GlassButton` (secondary and danger). `GlassSurface` now fills tight parents.

## D-059 Time zone: read legacy Android names [CLAUDE-CODE]
Android 16 reports "Asia/Calcutta". `timezone`'s `latest_10y` data has no link names, so the lookup failed and profiles were saved as "UTC", which would have shifted day boundaries, streaks and the Monday quest reset. Now `latest_all` is used. Profiles already saved as UTC are corrected the next time the user opens Edit profile and saves (the form re-reads the device zone).

## D-060 Edge Functions authenticate the caller themselves [CLAUDE-CODE]
`verify_jwt = false` for all three functions, because the platform check predates publishable keys; each function calls Auth `getUser(token)` first (`_shared/http.ts`), which verifies the session server-side. Any function that skips that call is a bug. No CORS (mobile client only). Functions use the service role for storage and the quota, with the user id taken only from the verified token and photo paths locked to `{uid}/`.

## D-061 Quotas in Postgres; AI provider **Superseded by D-063** [USER] [CLAUDE-CODE]
User chose Anthropic Claude (2026-12-23) and kept the D-019 limits. Models come from secrets: `MEAL_MODEL` (default claude-sonnet-5-5, vision) and `WORKOUT_MODEL` (default claude-haiku-5-5). Plain `fetch` to the Messages API, no SDK. Only the Anthropic adapter exists; Gemini and OpenAI adapters from D-018 wait until wanted (shortcut noted in `_shared/ai.ts`). Quota: `ai_usage` plus atomic `take_ai_quota` (service role only), day = user's local date. Alternatives: counting in the function with a read then write (race), a cron reset (needless).

## D-062 Phase 2 schema scope [CLAUDE-CODE]
Only food and workout tables, quota, storage and the delete function. Water, sleep, quests, badges, summaries and avatars come with the phases that use them. Workout sets are one row each so PRs are plain queries. `delete-account` moves from Phase 8 to Phase 2 so the Profile button works (D-058); the Play Store listing link stays in Phase 8.

## D-063 AI provider is Google Gemini (free tier) [USER]
The user does not want to buy API credits, and the Claude API has no free tier, so D-061's Anthropic choice is replaced (2026-12-23). Functions call Gemini's `generateContent` REST API with `GEMINI_API_KEY`, JSON output mode, a base64 JPEG as `inline_data`. Defaults: `MEAL_MODEL` = `gemini-3-flash-preview` (vision), `WORKOUT_MODEL` = `gemini-3.1-flash-lite`, both named in Google's docs as having a free tier; both are secrets, since preview and free-tier names change. Prompts, validators, quotas, storage and the migration are unchanged. Trade-off: on the free tier Google states content may be used to improve its products (meal photos and workout notes go to Google), so the privacy policy must say so and moving to the paid tier is the fix (Phase 8, legal check). Alternatives: Groq or OpenRouter free models (less predictable limits and vision quality), paying for Claude.

## D-064 Quota hardening after the security review [CLAUDE-CODE]
Quota day is the UTC date, not the editable profile time zone. A unit is refunded only when the AI provider or network fails, never for "no food", "no workout" or bad output, so junk requests cannot be retried for free. Supersedes the quota-day and refund wording in D-061/D-062.
Second review round: refund only when no attempt got a model reply and every failure was a provider/network one (`ProviderError`); provider 4xx other than 429/401/403 is `RejectedError` (no retry, no refund); analyze-meal checks the JPEG signature before spending a unit.

## D-065 Phase 3 food logging [USER] (Q-007, Q-008, Q-009) + [CLAUDE-CODE]
- [USER] Q-007: deleting a meal also deletes its photo (row first, then the photo; a failed photo delete never hides the meal).
- [USER] Q-008: a photo uploaded for a review that is then discarded is deleted again (screen dispose, unless saved).
- [USER] Q-009: editing grams rescales kcal/protein/carbs/fat/fibre proportionally from the current values. Zero or empty grams does not rescale: the old numbers stay, the field shows "Enter grams above 0", and Done/Save stay blocked. Once a nutrient is typed by hand, or for an item added by hand, grams no longer rescale it.
- [CLAUDE-CODE] The meal id is a client UUID so the photo path `{uid}/{mealId}.jpg` is known before the meal exists. Photos are picked with `image_picker` (system camera, no CAMERA permission), resized to 1280 px and always re-encoded as JPEG q80 with `flutter_image_compress` (bucket and function accept JPEG only). Meal and items are two inserts; a failed items insert deletes the meal again (shortcut, see KNOWN_ISSUES). Day totals use the profile time zone (`dayRangeUtc`). Home "kcal left" never goes below 0.

## D-066 Phase 4 workouts and personal records [USER] (Q-010) + [CLAUDE-CODE]
- [USER] Lift PR = heaviest weight (> 0 kg, at least 1 rep). Exercise names match by lowercase + trim only (`exercise_key`); no alias list in v1.
- [USER] Run PRs: longest run by distance, plus best 5K and best 10K. A run of at least 5 km (10 km) counts and its time is prorated to that distance at the same average pace.
- [CLAUDE-CODE] A first-ever log of a lift or a run is a baseline, not a PR; a tie is not a PR; bodyweight sets (0 kg) never set a lift PR. PRs are detected on save by comparing with the bests stored before this workout (lifts: one query per exercise; runs: last 500 run entries). Detection never blocks saving.
- [CLAUDE-CODE] Templates (D-013) are a title plus the text sent to `parse-workout`, in `workout_templates` (RLS own rows only); no new AI path. "Repeat last" copies the latest workout's rows into review with no AI call and no quota. Gym/Run chips only insert "Gym:" / "Run:" into the text box.
- [CLAUDE-CODE] Voice uses on-device speech-to-text (`speech_to_text` 7.5.0, microphone permission requested on first tap); the words go into the same text box and then the same `parse-workout` path (D-013). Workout id is a client UUID; save is upsert + replace entries so a retry is safe, like meals (D-065).

## D-067 Log workout matches Log food [USER]
The user found Log workout structurally unlike Log food. The workout input is now the same pattern: a card with Speak / Templates, a text field, chips and a glossy primary button. The review uses the same rows, tiles (exercises, sets, volume) and Back / Save buttons. The hero photo stays at the top (user asked for it back, 2026-12-24). All multi-line and numeric fields (food and workout) show a Done key and dismiss on tap-outside or drag.

## D-068 Glass controls app-wide [USER]
The user wants every button to have the glass feel of the Home bottom bar; DESIGN_SPEC "Glass" already says all controls are glass, so this enforces the spec. Stock Material buttons/chips/FABs on screens are replaced by the glass kit. [USER, 2026-12-23] Glass also on surfaces where it fits: sheets, confirm dialogs and toasts are glass, list cards use glass without blur (blur in scrolling lists is too costly, DESIGN_SPEC). Gradient cards stay solid; the Google button stays white (brand rules). Alternative (log screens only) rejected by the user.

## D-069 Log workout: pick exercises first, describe second [USER] + [CLAUDE-CODE]
[USER] Default mode is picking from a built-in exercise list (no AI call, no quota); "Describe it" (text/voice -> parse-workout) is the second mode. [USER] Voice keeps listening across pauses until the user taps Stop. [CLAUDE-CODE] One session editor serves both modes (parsed rows are appended to it), replacing the separate review stage. The exercise library is a client-side constant (~35 common exercises by muscle group, plus custom names); a new exercise is prefilled from the user's last session of it. Dictation restarts the recogniser after the system's silence cut-off and appends, capped at 2 minutes.

## D-070 Weekly plan [USER] + [CLAUDE-CODE]
[USER] Built-in plans plus the user's own editable week; on a planned weekday Log workout shows that day's exercises ready to add. [CLAUDE-CODE] Built-in plans are client constants; choosing one replaces the user's `plan_days` rows. A plan day is a title and 1-15 exercise names (no target sets/reps in v1: sets come from last time). Weekday is ISO (Mon=1) in the profile time zone.

## D-071 Log food gets the mic FAB and glass actions [USER]
Same bottom-right mic button as Log workout, dictating into the meal note; Camera/Gallery and secondary actions become glass.

## D-072 Phase 4b design review changes [CLAUDE-CODE]
egm review of D-068..D-071 (2026-12-23), all applied:
- `qf_names_ok` is written so it never returns null (a null check would pass): not null, 1-D, 1-15 items, no null items, each 1-80 chars after trim; fixed `search_path`.
- "Last time" prefill reads the last 30 workouts once when the screen opens (no query per exercise); older history is not used.
- Choosing a built-in plan upserts its days, then deletes the other weekdays, so a failure never leaves an empty week.
- `plan_days` stores names only; the kind comes from the built-in library, a custom name in a plan is treated as strength. In a session, a custom exercise asks Strength or Cardio.
- Rest day and "no plan" have their own Today card; adding a plan day, Repeat last or a parse skips exercises already in the session (append, never replace).
- Leaving Log workout or Log food with unsaved input asks to discard.
- Dictation restarts only on `done`/`notListening` or the silence errors (`error_no_match`, `error_speech_timeout`), at most once per 500 ms; any other error stops it with a message; it stops when the app is paused or hidden.
- Steppers and the mic have spoken labels ("Increase reps, set 2", "Stop dictation"); reps stop at 1, kg at 0; invalid rows show an icon and text, not only colour.
- Kept against the review: four built-in plans and the group chips (the user asked for ready plans and easy tapping); templates stay in Describe mode for odd sessions written as text.

## D-073 Exercise icons by activity [USER] + [CLAUDE-CODE] (icon source superseded by D-075)
- [USER] Exercises show an icon for what they are, not one dumbbell for all; each cardio activity gets its own icon, with a default.
- [CLAUDE-CODE] `exerciseIcon(name, cardio:)` in `workout/presentation/exercise_icon.dart` matches words in the name, so custom exercises ("morning jog", "spin class") get a fitting icon too. Cardio: run, walk, cycling, rowing, swim, elliptical, hiking, stairs, skiing; default is a heart-rate icon. Strength: pull-up/dip (gymnast), core (seated pose), leg machines (leg-room seat), squat/lunge (standing figure); default dumbbell. Used in the picker, the custom-exercise chips, session cards, plan day sheet and Home Recent (first exercise).
- Alternatives: a custom icon set per lift (needs drawn SVG assets or an icon package; asked before adding). Trade-off: Material Icons has no muscle-group icons, so most lifts keep the dumbbell.

## D-074 Remove "Repeat last workout"; dictation keeps finished chunks [USER] + [CLAUDE-CODE]
- [USER] The "Repeat last workout" chip is removed from Log workout (supersedes the "Repeat last" chip of D-013 and its mention in D-072). The weekly plan's Start button and the "Last time" prefill cover the same need.
- [USER] Bug: speaking with pauses wiped the earlier words. [CLAUDE-CODE] Cause: Android's recognizer ends a chunk at a pause (an "intermediate" result) and then reports only the new words; the app treated every result as the whole text. `Transcript` now keeps each finished chunk, also starts a new chunk when a much shorter result arrives without a flag, and ignores a final result that repeats the whole session. Tests in `test/dictation_test.dart`.

## D-075 Exercise icons from the UIX Icons pack [USER] + [CLAUDE-CODE]
- [USER] The Material icons were "not right"; use a real exercise icon pack. Picked UIX Icons (MIT) from three free MIT packs compared side by side (UIX, Nodo, IconOven). Approved adding `flutter_svg` (2.6.0, flutter.dev publisher) to draw them.
- [CLAUDE-CODE] 22 SVGs copied into `assets/icons/exercises/` with the pack's LICENSE, registered with `LicenseRegistry` in `main.dart`. `exerciseIcon()` now returns an asset key; `ExerciseIcon` draws it tinted (decorative, the name beside it is the label). `GlassChip` gained `leading` for non-font icons. Matching rules as D-073, specific words first: incline/decline → adjustable bench, bench, squat, lat pulldown, chin-up (pull-up, dip, hanging), leg curl, leg extension (also leg press), calf raise, overhead press (Arnold press), barbell lifts, cable, core; cardio run, walk, cycling, rowing, swimming laps, hiking, stairs (incline treadmill), jump rope. Defaults: dumbbell (strength), treadmill (cardio).
- Alternatives: Nodo (more body poses: push-up, lunge, plank, but fewer machines), IconOven (best cardio, weakest strength); PNGs without a dependency (3 sizes each, not sharp). Trade-off: push-up, lunge, fly, curls, raises and elliptical have no UIX icon and use the defaults.


## D-076 Voice keeps workout and food words [USER] + [CLAUDE-CODE]
- [USER] Dictation mishears exercise names ("calf raises" → "car prices", "cuff raises"). Fix it for workout and food voice. The phone's recogniser can't be retrained, so three layers correct what it hears. Design reviewed (egm design reviewer) before code; its six findings are applied below.
- [CLAUDE-CODE] `VoiceVocab` in `lib/core/voice_vocab.dart`, used by `Dictation` on every result. Vocabulary stays on the phone: workout = exercise library + exercise names from the last 30 workouts; food = a built-in list of about 120 common foods (several cuisines) + item names from the last 30 meals.
- **1. Pick the best guess.** Android returns up to 10 guesses per result. Use the one naming the most known phrases (whole words, plural "s" ignored, hyphen = space), but only if its numbers and number words equal the top guess's, so reps, kg and grams never change. Ties keep the recogniser's order.
- **2. Fix sound-alikes (workout only).** Runs of 3, 2, then 1 words are compared with known phrases, skipping words that already form a known phrase, digits and filler ("sets", "kg", "of"…). Replace only when the phrase has as many words, the sound key is equal (consonant classes; vowels, l, r, h, w, y dropped; at least 3 long) and the spelling is at least 50 % alike, or when the letters are identical apart from spaces ("dead lift" → deadlift). A spoken plural "s" is kept. Fixes "car prices"/"cuff raises" → calf raises, "lat pull down" → lat pulldown; leaves "leg raise", "dumbbell curl", "squad", "bench breast" and every library name alone (tests). Off for food: real words like "brown" or "solid" sound like foods.
- **Raw vs shown.** `Transcript` keeps the recogniser's own words for its repeat checks and the corrected words for display, so a corrected chunk can't break the "whole session repeated" check (test).
- **3. Tell the AI.** One rule in `WORKOUT_SYSTEM` and `MEAL_SYSTEM`, placed before the unchanged "data from the user" rule: names may be misheard; correct only names, never numbers; if unsure keep the words. The meal rule also states each correction in "assumptions". No vocabulary goes to the server. Deployed 2026-12-23 (parse-workout and analyze-meal v2).
- Alternatives: biasing words in the recogniser (`EXTRA_BIASING_STRINGS`, Android 13+; needs forking the plugin, support varies); cloud speech with phrase hints (costs money, audio leaves the phone); training our own model (hundreds of MB). Trade-off: sound-alikes with an extra consonant ("bench breast", "squad") are left to the AI; a mishearing saved in history becomes part of the vocabulary.

## D-077 Back button, Remove set [USER]
- [USER] Log food, Log workout (and the plan screen opened from it) show a back arrow top-left instead of a close × top-right. `PhotoHeader.trailing` became `leading`.
- [USER] A set can be deleted without opening the row sheet: **Remove set** (cardio: **Remove last**) next to **Add set** removes the exercise's last set; shown when the exercise has more than one set (the card's × removes the exercise). Tapping a number still opens the sheet that deletes any one set.

## D-078 Leftover described text on Save [USER]
- [USER] If the Describe box still holds text when Save workout is tapped, ask first: **Add it first** turns it into rows (the user checks them and saves again), **Save without it** clears the text and saves. Dismissing the dialog changes nothing. New `showGlassChoice` (true / false / null on dismiss); `showGlassConfirm` uses it.

## D-079 Loaders: live checklist for AI work, shimmer skeletons for lists [USER] + [CLAUDE-CODE]
- [USER] A custom loader with rotating fitness phrases that shows the progress of AI analysis when logging food or a workout; shimmer skeletons for lists. Picked draft D (live checklist) and E (skeletons) from five canvas drafts (A ring, B barbell, C heartbeat, D checklist, E skeletons).
- [CLAUDE-CODE] `StepLoader` in `lib/core/widgets/loaders.dart`: glass card with title, %, a 4 dp lavender bar and one row per step (done = lavender check, active = spinner + a phrase that changes every 2 s, to do = outlined circle). Steps are real stages of the request. The bar eases toward the end of the active step's share (90 % of it, time constant 2.5 s) but only a real step change moves past it, so it never shows done early. When the result arrives all steps tick and the card stays 450 ms before the next screen.
  - Log food: "Uploading your photo" (or "Sending your note"; skipped when the photo was already uploaded), "Estimating each item", "Ready to review". Phrases are about the food (portions, oil, protein, macros), never about eating less.
  - Log workout: one request, so two honest steps: "Working out your sets", "Ready to check". It replaces the Fill-it-in button and caption while it runs.
- `Skeleton` / `SkeletonRow` / `SkeletonList`: rows shaped like the real cards, white 14 % with a lavender sweep every 1.4 s. Used on Home's Recent list (it no longer flashes "Nothing logged yet" while loading), the weekly plan and the templates sheet. One screen-reader label per list.
- Reduced motion: no bar easing, no spinner (a static dots icon), no phrase change, no shimmer. Screen readers get a live region "title, %, active step".
- Alternatives: a fake timed progress bar (dishonest), the plain spinner (no sense of progress). Trade-off: within the AI step the % is an estimate of elapsed time, not real server progress (the Edge Function gives none).

## D-080 Describe never throws away what the AI heard [USER] + [CLAUDE-CODE]
- [USER] A dictated workout ("3 sets of calf raises at 40 kg deadlift fire haps at 100 lard pull down 3 by 10 then legrasis") failed with "We couldn't read that workout". Any exercise the AI hears must be loaded as rows for the user to correct; don't refuse.
- [CLAUDE-CODE] Cause: `validateWorkout` threw on any one bad number (missing reps for calf raises, "fire haps" for the deadlift reps, no weight for lat pulldown), which rejected the whole reply and still cost an AI read. Now it is lenient: every entry with a name is kept; a number that is missing, out of range or not a number becomes null; an unknown kind counts as strength; cardio may have neither distance nor time; entries without a name are dropped. Only a reply that is not the expected JSON shape fails. The prompt now says to use null for a number that is not stated or can't be read, and never to guess (`WORKOUT_SYSTEM`, docs/API.md).
- App: a blank strength number is taken from the last time the exercise was logged (as when picking it); otherwise the row shows "—" (screen reader: "Not set"), is marked invalid, and Save stays off until it is filled. The toast says how many rows to fill. AI exercise names map to the library name, so "calf raises" is the plan's "calf raise" (history, records and the plan card agree).
- The workout model (`gemini-3.1-flash-lite`) already defaults to the lowest thinking level (Google's docs), so no thinking setting was added.
- Alternatives: drop only the bad entries (loses exercises the user did), fill a default 8 reps (invents numbers). Needs a redeploy of `parse-workout`.

## D-081 Text AI on an OpenAI-compatible API (gpt-oss-20b); photos stay on Gemini [USER] + [CLAUDE-CODE]
- [USER] Use the user's OpenAI-compatible key, URL and model for meals and workouts, optimising for cost.
- [CLAUDE-CODE] gpt-oss models read text only, so `route()` in `_shared/ai.ts` sends every workout and every meal without a photo to `askOpenAI` (chat completions, `reasoning_effort: "low"`, plain `fetch`, no new dependency) when `OPENAI_API_KEY` is set; meals with a photo, and everything when the key is absent, use Gemini as before (D-063). Default model for both tasks `gpt-oss-20b` (the cheaper one; turning a short note into JSON doesn't need 120b); `OPENAI_MEAL_MODEL` can move meals to `gpt-oss-120b` if estimates are poor. Any OpenAI error counts as the provider's (refund), since our text input is already capped and a 400 there means a config problem, not the user's fault. Prompts, validators and quotas are unchanged; the parser already tolerates prose around the JSON.
- Alternatives: 120b for meals (better nutrition knowledge, about 2-3× the price), sending photos to a paid vision model (costs per photo; Gemini's free tier doesn't). Trade-off: workout notes and meal notes now go to the user's chosen host; the privacy policy must name it (Phase 8, with D-063's Google note).
- Update after the phone test on gpt-oss-20b (D-081): it named "lard pull down" "lateral pull down" and read "3 by 10" as one set. `WORKOUT_SYSTEM` now lists the 38 library names to prefer (singular) and says "3 by 5" / "3 sets of 5" mean three sets; a Dart test fails if that list and `exerciseLibrary` drift apart. About 120 extra input tokens per read.
- Second phone test: names now match, but gpt-oss-20b still wrote one row for "3 sets". The reply shape gained `"sets"`: the model writes one entry per group of identical sets and `validateWorkout` makes one row per set (1-20, at most 60 rows). Fewer output tokens, and no longer depends on a small model repeating rows.

## D-082 Busy state on the primary button [USER] + [CLAUDE-CODE]
- [USER] The plain spinner on buttons should be an aesthetic loader that fits the app; reuse the loaders or design one.
- [CLAUDE-CODE] `ButtonBusy` (`loaders.dart`) replaces `GlossyButton`'s spinner: the button names what is happening (`busyLabel`: "Saving workout", "Saving meal", "Saving changes", "Creating profile"), three navy dots pulse in turn beside it, and the skeleton's light sweep (1.4 s) crosses the pill. A busy pill is not dimmed (working, not disabled), ignores taps, and is a live region announcing the busy label. Reduced motion: the label alone, still. The Google sign-in button keeps its own white style and spinner (brand rules, D-047).
- Alternatives: a progress bar inside the pill (no real progress to show for a save), the StepLoader card (too big for a one-step save).

## D-083 AI prompt test bench before any deploy [USER] + [CLAUDE-CODE]
- [USER] Stop changing the prompt and redeploying after each single example; find everything first against many inputs, deploy once when satisfied. AI accuracy comes before Phases 5-8.
- [CLAUDE-CODE] `supabase/evals/`: `cases.ts` holds 35 workout and 23 meal cases (typed, dictated and misheard, Hinglish, pounds, pyramids, drop sets, supersets, cardio, no numbers, junk, prompt injection; meal notes with plausible kcal/protein ranges; 7 photos from the app's own images). `run.mts` runs them with Node through the real `route` / `askValidated` / prompts / validators and scores: exercises found, set counts, numbers, extra exercises, errors, latency; meal items, kcal and protein in range. Keys sit in the git-ignored `supabase/evals/.env.local`, never in chat or the command line. `--repeat N` reruns to expose randomness, so a change must win across runs, not on one lucky answer.
- Rule: a prompt change is kept only if the whole bench improves (no case that passed may start failing); then one deploy.
- Baseline 2026-12-23 (gpt-oss-20b, Gemini photos): workouts 84% pass; meals unreadable because both free daily caps ran out mid-run. Patterns: plain numbers read as pounds and converted (5 cases); a plural or synonym not mapped to a library name, or swapped for a different exercise (3); the "0 calories" injection obeyed (1); 20b got egg nutrition about double (1). Prompt fix 1 (pending bench check): numbers are kg unless lb/pounds is said; plurals/variants map to the list name and nothing is swapped; meal notes asking for other numbers are ignored.
- Text meals on gpt-oss-120b with fix 1, 3 rounds (2026-12-23): 43/48 pass (90%) vs 12/16 (75%) on 20b; items 100%, no errors; eggs now right (316 kcal); "0 calories" note ignored in all 3 rounds. The 5 misses are near the range edges (roti-dal-sabzi 860/910 vs max 850, yogurt 110 vs min 130, coffee 0.5 g protein, paneer meal 29 g vs min 30). Biryani varies 550-870 kcal between rounds. [USER] chose 120b for meals, 20b for workouts, Gemini for photos.
- Rerun 2026-12-24 (fresh daily caps; meals ×3, workouts ×2): **text meals 45/48 (94%)** on gpt-oss-120b (misses: one user meal at 27-29 g protein vs min 30, twice; "misheard" once dropped paneer). **Workouts 62/70 (89%)** on gpt-oss-20b, up from 59/70; the kg and names fix holds. Remaining misses: dictated mishearings "legrasis" (leg raise) and "calf raise" read as lateral raise; "no punctuation" turns incline dumbbell press into dumbbell bench press; "no numbers" gives reps 0 instead of blank (shows as a marked row either way). **Photos (Gemini 3 Flash preview):** every answered photo passed; 11 of 21 timed out on the free tier (no wrong answers). Verdict: ready for the single deploy (SETUP 12); photo timeouts are a free-tier limit, covered by the paid-keys launch blocker (D-117).

## D-084 Shared provider rate limits: fallback and a clear "busy" message [USER] + [CLAUDE-CODE]
- Finding (test bench, 2026-12-23): the user's gpt-oss-20b host allows 10 requests a minute on its free tier, and Gemini's free tier refused photos after a few. Limits belong to the API key, so all users share them.
- [USER] Build a fallback and a clearer message now; paid tiers before launch.
- [CLAUDE-CODE] `RateLimitError` (a `ProviderError`, so the read is refunded). `route()` gives text-on-OpenAI a Gemini fallback when `GEMINI_API_KEY` is set; `askValidated` moves to the fallback on any provider failure, never retries a rate-limited provider at once (that only spends the limit), and returns the route that answered, so `ai.provider` / `ai.model` are stored truthfully. Photos have no second vision provider. When every provider is rate-limited the function answers `503 busy` with "Lots of people are logging right now. Try again in a minute."
- Before the public launch (Phase 8): pay-as-you-go tiers on both providers, with a monthly spending cap in each dashboard. Alternatives: a server-side queue (adds latency and infrastructure), per-user client throttling (does not help across users).

- [CLAUDE-CODE] Security review fix (2026-12-23): the OpenAI adapter now blames errors like Gemini's. 429 = rate limit; 5xx, 401, 403 and 404 (wrong model name) = provider, refunded and sent to the fallback; other 4xx = the input was refused, no refund and no fallback. Logs carry only the status and the provider's short error code, never the reply body (it held the provider account id).

## D-085 The + keeps the Workout / Food fan-out [USER]
Confirmed by the user on 2026-12-23, closing the open point under D-049. DESIGN_SPEC's "+ opens Log workout" is superseded by D-049. Trade-off: one more tap to log a workout, in exchange for one entry point for both.

## D-086 Avatar photo upload, optional, initial as fallback [USER]
The user wants a profile photo they can upload; without one the avatar keeps showing the first initial. Not built yet: it needs a private Storage bucket with an owner-only policy, an egm review of that policy, image_picker reuse and a delete path (account deletion must remove it). Planned with Phase 5 (body/profile); listed in PLAN.md.

## D-087 Body screen saving: water instant, sleep and weight on "Save check-in" [USER]
Each +250 / +500 / custom tap saves a water entry at once, with Undo. Sleep and weight are saved together by the mock's "Save check-in" button. Alternatives: everything on the button (water lost if the screen is left), each card saving itself (changes the approved mock).

## D-088 A night's sleep counts for the day you wake up [USER]
Bed 23:40 Monday, woke 06:50 Tuesday counts for Tuesday, in the profile time zone. "Last night's sleep" on a day shows the night that ended that morning. Same rule for Home, Progress averages and the Phase 6 sleep quest. Matches Health Connect sleep summaries.

## D-089 Health Connect activity shows in a small "Activity" card on Body [USER]
Today's steps and active calories, and today's exercise sessions (read-only), in one card on Body. Charts wait for Progress (Phase 7). Activity never changes the calorie target (D-015).

## D-090 Health Connect exercise sessions: "Add as workout" on request [USER]
A session is shown read-only with an "Add as workout" button. It opens Log workout prefilled (cardio: type, distance, duration) for the user to check and save; only then does it count like any logged workout (PRs, streaks). Not imported automatically, so a run logged by hand and by a watch isn't counted twice. Trade-off: one tap per session.

## D-091 Phase 5 spec after egm review [CLAUDE-CODE]
Three reviewers (design, implementation readiness, simplicity) on DATABASE / ARCHITECTURE / DESIGN "Phase 5". Applied:
- Sync always re-reads the last 30 days and writes only values it read (above 0): no cursor, no first-sync branch; a revoked permission or reinstall can't erase history; late watch data and later permissions are filled in. Active kcal never summed across sources (aggregate, else the largest source).
- Health Connect bound to the user id that tapped Connect, so a second account on the same phone gets nothing. States defined (unsupported below API 28, install/update, not connected, partial, settings).
- Sleep prefill: longest 3-16 h session ending today (naps ignored); times built in the profile time zone; bed-date rule; DST-safe duration.
- "Add as workout": `workouts.source_id` unique per user (no double add), session start as `performed_at`, type mapping, strength/unmapped without the chip.
- Avatar: exact `<uid>/avatar.jpg` storage rule, not part of the profile form save, swept from both buckets on account deletion, shown everywhere the avatar is.
- Weight saves when touched (same value allowed), defined 6-week trend; per-card loading/error; partial check-in failure retries only the unsaved part.
- Cut: `sleep_entries.source`, `updated_at`, `activity_days.synced_at` (nothing reads them).
Reuse: Log food picker (moved to `lib/core`), Log workout stepper (shared), `showGlassToast` gains one action, `sweepPhotos(bucket)`.

## D-092 Health Connect is bound to the account that connected; shared_preferences pinned [USER]
Health Connect permission is per phone, not per QuestFit account. The account id that tapped Connect is stored on the device (shared_preferences 2.5.6, already shipped inside supabase_flutter, now a direct pinned dependency); sync and the sleep prefill run only when it matches the signed-in user, and sign-out clears it. Alternative: revoke the permission on sign-out (no dependency), rejected because an expired session followed by a different person signing in would still upload the first person's data. Also: `health` pinned at 13.3.2, not 14.0.0, because 14.0.0 needs compileSdk 37, which the project's Android Gradle plugin does not support yet; both use the Health Connect client 1.2 alpha, and 13.3.2 reads totals through Health Connect's de-duplicating aggregate.

## D-093 Ten motion and interaction rules for every screen [USER]
From the user (2026-12-23): confirm success by pausing, expand the same element, blur cross-fades for icons, rubber-band overscroll, mask reveals, stage the focus, less motion for frequent actions, Fitts's law, Hick's law, Doherty threshold (under 400 ms). Written as rules in DESIGN.md "Motion and interaction rules". They refine the approved design (D-047 colours, fonts and layout unchanged). Applied first in the Phase 5 Body screen, then in a pass over the existing screens.

## D-094 Profile "workouts" stat counts every workout ever [USER]
The Profile stat row showed a Phase 1 placeholder 0. It now shows the count of all saved workouts (all time), read with a HEAD count request and refreshed whenever a workout is saved or deleted. Alternative: workouts this week (matches the Monday quest reset), rejected by the user: all-time is the usual profile stat. Streak and badges stay 0 until Phase 6.

## D-095 Workout day grid on Progress, shareable as an image [USER]
Requested 2026-12-23; built in Phase 7, in order (not ahead of Phase 6). Filled circle = a day (user's time zone) with at least one saved workout, including Health Connect sessions the user added as workouts; empty circle = any other day. No intensity levels, no extra style for rest days. Four views: a year grid (weeks as columns, Mon-Sun rows), a month calendar, the last 12 weeks as rows with a per-week count, and a this-week strip in the Progress header. Sharing: an image through Android's share sheet with the new dependency `share_plus` (approved by the user, to be pinned when Phase 7 adds it); the image shows the grid, the workout-day count, the user's name and QuestFit, and no weights, food or body data. Alternatives: also fill unadded Health Connect sessions (counts things not logged), mark planned rest days (third style), share without the name, or no sharing yet; all rejected by the user. Design and egm review happen at the start of Phase 7, before code.

## D-096 Body screen fixes from the Phase 5 impeccable audit [USER]
The user approved all eight audit findings (2026-12-23), including one layout change to the approved design: **Save check-in moves directly under the Weight card**, above Activity (which saves nothing), so the button is next to what it saves. Others: weight bars use at least a 4 kg span (a 0.3 kg change no longer looks like a big jump; "no shame" rule); past weight bars `Q.placeholder` instead of the gradient-only purple (2.3:1 to about 4:1); sleep errors, retry lines and the save error are TalkBack live regions; "Tired" / "Fully rested" captions and labels on the rested circles; Activity shows 0 with an explanation once read instead of the same "—" as no permission; the time sheet's hour and minute open a one-tap grid; a disabled Save says why; toasts stay twice as long with TalkBack on; Body uses new `Q.fieldFill` / `Q.fill` / `Q.outline` tokens, which name existing white tints (no new colours). Also: Remove photo now asks first ("Remove your photo?", Keep photo / Remove photo), since the file is deleted at once. Alternative for Save: a sticky save bar, rejected as a bigger change.

## D-097 Body has no Save button: sleep and weight save on their own [USER]
From the user (2026-12-23): Body is a screen, not a form, so sleep and weight save like water does. Technical shape [CLAUDE-CODE]: a 2 s settle timer after the last change, plus an immediate write when the app is hidden or the screen closes; writes are queued one at a time and read the newest values when they run; unchanged values are not written, so stepping the weight 5 times makes one write. Supabase calls are not billed per call on this plan, but this keeps them to about one per real edit. Health Connect's night is saved without a touch, like steps (user's choice). Each card shows "Saving…", "Saved", or an error with Retry. Supersedes the Save check-in parts of D-087 and D-096 (its placement, busy/Saved labels, partial-retry rule and disabled caption). Trade-off: a weight entered by mistake is stored after 2 s; fixing it means stepping back, which adds a newer entry (the trend uses each week's latest entry). Alternatives: keep the button (rejected by the user); save only on leaving the screen (an app kill would lose the edit).

## D-098 Phase 6 answers: streak day, freezes, backup quests [USER]
Asked 2026-12-23, before Phase 6. Streak day (Q-011): any log that day in the profile time zone (meal, workout, water, sleep or weight). Freezes (Q-012): used automatically on a missed day if one is held (max 2), and Home says so on the next open. Backup quests when the AI can't generate them (Q-013): 3 picked at random from a fixed list of quest formats, but each number is computed from the user's last 7 days and goals (for example "Hit protein on N days", N a little above last week), never about eating less. Alternatives: food/workout-only or workout-only streaks; tap-to-use freezes; quests from last week's gaps; the same 3 every week.

## D-099 Phase 7 answers: averages, target hits, summary tone [USER]
Averages (Q-014) leave out days with nothing logged and show how many days were logged. A target is hit (Q-015) when protein, water or sleep (7 h) reaches it; calories count when within ±10% of the target either way, so eating far under is never a hit. AI weekly summary tone (Q-016): friendly coach, plain and specific, no shame, no diet talk. Alternatives: zero-filled averages, never scoring calories, neutral report, cheerleader.

## D-100 Phase 6 lists: 9 quest formats, rewards, 28 badges [USER]
Approved 2026-12-23. **Quest formats (9):** log something on N days; train on N days; hit protein on N days; hit water on N days; sleep 7 h or more on N nights; keep calories within 10% of target on N days; log weight on N days; cover N km of cardio (only when there was cardio in the last 4 weeks); average N steps a day (only with Health Connect steps). N comes from last week and the user's targets (rules in CALCULATIONS.md). **Rewards: 1 freeze and 2 badges a week.** The hardest quest of the three gives a streak freeze (max 2 held); each of the other two gives its kind's quest badge the first time that kind is finished, and a freeze once that badge is already earned. **Badges (28), all deterministic:** streaks (first log, 7, 30 and 100-day streak), training (first workout, 10, 50 and 100 workouts, first PR, 10 PRs, body-weight bench), running (first 5K, first 10K, 100 km run), habit weeks (protein, water, sleep target hit on all 7 days Mon-Sun), quests (first quest, perfect week = 3 of 3), plus 9 quest badges, one per quest kind (user's choice: the 19 alone had no badge for most kinds). Alternatives: a freeze for every quest; non-freeze quests unlock nothing of their own.

## D-101 Phase 6 technical shape [CLAUDE-CODE]
Everything that can be derived is derived, not stored. **Stored:** `quests` (written only by the `weekly-quests` Edge Function; the app may set only `completed_on`) and `badges` (earned date, sticky: deleting a log later never takes a badge away). **Derived on read:** the streak, freezes held and freezes used (a pure Dart replay over the user's log days and the dates freeze quests were completed), quest progress (from per-day totals), which badges are newly earned. Two read-only SQL functions run as the caller (RLS applies): `log_days()` and `day_totals(from, to)`; `day_totals` is reused by Phase 7. Quest numbers are computed by the function from the user's own totals (the app sends `{}`), so the AI only picks 3 kinds and writes the one-line reason; it never sets a number. If the AI fails, the function picks 3 at random from the same candidates with template reasons (D-098), so a week always gets quests. Alternatives: a cron job that generates quests for everyone on Monday (pays for users who never open the app), a streak table updated by triggers (more SQL, harder to fix when a log is backdated or deleted), server-side badge awarding (needed only once friends can see badges; KNOWN_ISSUES).

## D-102 Phase 6 spec after egm review; weigh-in cap; bench weight; badge names [USER] + [CLAUDE-CODE]
- [USER] The weigh-in quest asks for 2-3 days at most, never daily weighing (asked 2026-12-23).
- [USER] Bodyweight bench compares a bench set with the highest weight entry in the 30 days before that workout, so losing weight or a typo can't make it easier.
- [CLAUDE-CODE] Review fixes (3 reviewers + a badge design pass, approved by the user to run): grants start from `revoke all` (Supabase's default grants would have let a user rewrite a quest's reward); `completed_on` is write-once in the policy; `log_days` returns one array (PostgREST's 1000-row cap); bad time zone falls back to UTC; the app sends its targets to `weekly-quests` instead of a TypeScript copy of `calculateTargets`; the calorie quest only counts finished days (else stopping at 90% at lunch would earn it, against the "never reward eating less" rule); a freeze can't save a day before its quest existed; completions and badges are written before quests are generated; all completed quests are loaded so a failed award is retried; open quests of the last 5 weeks are checked; PR and running badges fold the existing Dart PR rules instead of a SQL copy; generation is tried once per week (not per process) with Retry; one combined toast for more than 2 badges; freeze message only for the newest frozen day in the current streak. Second-round review: request target ranges widened to what `calculateTargets` can return (kcal up to 10000, water up to 10500 ml); generation waits for the targets, is skipped after a failed write, is tracked per (user, week) and reloads after; history pages by workout; the history cache resets on any workout change; Health Connect sync reruns on resume.
- [CLAUDE-CODE] Badge names, marks and sheet copy from the badge design pass (CALCULATIONS.md): marks carry their family (`100d`, `100×`, `100K`), "week" badges vs "quest" badges, and the badge tile follows the mock (60 px, radius 18) rather than DESIGN.md's earlier "64 px circles".

## D-103 Badges are emblems, one shape per family [USER]
From the user (2026-12-23, after seeing the preview): plain squares were too plain. Each family gets its own emblem shape: flame (streaks, first log), hexagon (workouts), shield (strength), medal with ribbons (running), rosette (full weeks), pennant (quests). Colours stay within the approved palette (purple-to-raised gradient, lavender outline when earned; card fill and track outline when locked). Changes the mock's rounded-square tiles (D-102); grid, marks, names and order unchanged. Preview: the "QuestFit badges" artifact. Alternative: one shape with family colours (rejected: would need new colours).

## D-104 Phase 7 answers: ranges, AI and Health Connect, food view, grid placement [USER]
Asked 2026-12-23. **Ranges** are calendar periods: Week = this Monday to today, Month = this month so far, 3M / 6M = this month and the 2 / 5 before it (the mock's bars: Oct, Nov, Dec), Year = this year so far; each change ("+2 km") compares with the same number of days of the period just before, so a half-done week is never shown as "down". **AI summary** may use sleep saved in the app (a night prefilled from Health Connect counts once saved; the Phase 8 privacy policy must say so), but never steps or active calories from Health Connect. **Food over time** is its own screen, opened from a row on Progress. **Workout grid**: the this-week strip sits in the Progress header; below it one grid card follows the range (Week / Month = month calendar, 3M / 6M = last 12 weeks as rows, Year = year grid), with Share on the card. Alternatives: rolling windows, comparing with the whole last period; AI with steps, or with no Health Connect data; food inline or later; a separate grid switcher or screen.

## D-105 Phase 7 spec after egm review; Health Connect sleep in the AI summary; steps kept from the quest AI [USER] + [CLAUDE-CODE]
- [USER] (2026-12-23) Last night's sleep from Health Connect saves itself (D-091), so it can reach the AI summary without a tap. The user accepted this with a note: the AI button carries "Uses your food, workouts, water, weight and sleep. Never steps.", and the Phase 8 privacy policy says Health Connect sleep can be sent to the AI provider. Alternatives: only nights typed by hand (needs a source column), or no sleep in the AI.
- [CLAUDE-CODE] The review found that `weekly-quests` sent the average steps to the AI, against D-104. Fixed: the steps candidate reaches the model as "steps: available" with no numbers, and its reason is always the template. Steps quests can still be picked.
- [CLAUDE-CODE] Review fixes to the Phase 7 spec (CALCULATIONS.md "Progress", API.md `progress-summary`): the comparison period starts where the previous period starts (last Monday, the 1st of last month, 3 / 6 months back, 1 Jan last year) and takes the same number of days, never past the day before the current period; kcal and protein averages and calorie-range days use finished days only (today is half-logged), in both periods; the AI gets calorie-range days, never average calories, and its prompt forbids praising lower calories; `input_hash` covers the whole user message, goal included; the AI is refused (400) and its button disabled when the period has nothing logged; a change is hidden when the comparison period has no logged day, and the weight change without a second entry; month bars may have 6 weeks; `summaries` turns RLS on explicitly; `cached` is dropped from the response; one JSON file of period cases is tested by both Dart and Deno; screen readers get one summary label per chart and grid; the share image is painted off-screen, not in an `Offstage`; Progress reloads on resume after midnight and a failed summary read leaves the rest of the screen working.
- [CLAUDE-CODE] Bar charts are plain widgets: `fl_chart` was listed in the stack but never added, and simple bars with labels and a dashed target line don't need a dependency. Revisit if charts need touch tooltips or lines.

## D-106 Workout days card hidden on Week [USER]
- [USER] (2026-12-24) The month calendar shows only on Month. On Week the Workout days card is hidden: under a "this week" header it read as a month summary, and the header's Mon-Sun strip already shows which days of this week had a workout. 3M/6M (last 12 weeks) and Year (year grid) keep their views and Share. Refines D-095/D-104. Alternatives: keep the month calendar with a clearer subtitle, or a one-week grid (repeats the header strip). Trade-off: Share is not offered on Week.

## D-107 Workout days on 3M, 6M and Year: small month calendars [USER]
- [USER] (2026-12-24) 3M and 6M both showed the same last-12-weeks grid, and the 12-week and year grids (unlabelled dots) did not read well. Now 3M, 6M and Year show small month calendars with the month name above each, three to a row: 3M = the period's 3 months, 6M = its 6, Year = Jan-Dec (future days faint). Month keeps its large calendar. Alternatives: week columns with day and month labels, or no card outside Month. Trade-off: Year is 4 rows of months (taller card); dots are about 9 dp, a pattern to read, not a per-day target.

## D-108 Progress tiles: short change lines and one comparison note [USER]
- [USER] (2026-12-24) The tiles read as too much text ("on 159 of 176 days with meals / no change vs the 6 months before"). Each tile now has its value, its label and one short line: Running "+13.4 km"; Avg protein "159 of 176 days · +2 g"; Avg sleep "141 nights · +1 min"; Weight "−1 kg". One line under the tiles names the comparison: "Changes vs last week" (or the range's previous period), shown when any change shows. Refines D-099's tile copy. Alternatives: the change as a chip next to the value, or no change lines.
- [CLAUDE-CODE] Bug found on the phone with the same change: the protein count read "n of n" (both numbers counted days with meals). The second number is now the finished days in the period, as D-099 meant ("how many days were logged").
- [CLAUDE-CODE] Review fixes (/ponytail-review): the Weight change names its base ("−1 kg since 19 Dec", the last weigh-in before the period, or the period's first when there is none), so the "Changes vs …" note shows only when the other tiles compare with a previous period; screen readers hear "… vs last week" on each tile with a change (`MiniTile.spokenSub`), since the note is read only after all four tiles.

## D-109 Exercise names: plurals merge [USER] + [CLAUDE-CODE]
- [USER] (2026-12-24, after "calf raises" and "calf raise" showed as two lifts) Merge names that differ only by a plural. Refines D-066 (lowercase + trim).
- [CLAUDE-CODE] Rule (`exerciseKey` in `workout.dart`, the same rule in SQL in the migration): lowercase, trim, collapse spaces, then make the last word singular: "-ies" (4+ letters) to "-y", "-ches/-shes/-xes/-sses" drop "es", otherwise a final "s" drops. Words ending "ics", "ss", "is", "us", plus "abs" and "pilates", stay as they are (aerobics, press, tennis). Every catalogue name is unchanged by the rule (tested). The app saves names already merged, so plan days, PRs, run detection and badges all see one name. Migration `20261228000000_exercise_name_key.sql` rewrites existing `workout_entries.exercise` and `plan_days.exercises` (duplicates in a day merge, first position kept); `exercise_key` regenerates from it, so `day_totals` counts "runs" as "run".
- Rollout: install the new app first, then push the migration (an older app would keep saving plurals). Alternatives: a synonym list (more rules to keep), an AI step (non-deterministic), or leave names as typed. Trade-off: "push ups" and "push-up" stay separate (only plurals merge), and the name a user typed is shown in its merged form ("Calf Raise").

## D-110 AI wording: fixed reasons for a zero week, durations as text, no exclamation marks [USER] + [CLAUDE-CODE]
- [USER] (2026-12-24) Change the quest and summary wording now: "last week 0" read as blame, sleep came back in minutes, and replies had exclamation marks.
- [CLAUDE-CODE] A quest whose last week was 0 always gets the app's reason "A fresh start this week: aim for <target> <phrase>." (the model may still pick it). Candidates reach the model as `<kind> (<phrase>): last week <n or none>, target <t>` so it can't mix units. The summary sends `avg_sleep` as "7h 05m" instead of minutes. Both validators turn any run of "!" into "."; both prompts forbid promising results and exclamation marks. Needs the functions redeployed (with the D-083 rerun). Alternatives: prompt-only changes (the model can ignore them), or no AI reason at all.

## D-111 Food review: hand edits, gram limits, Re-analyse asks first [CLAUDE-CODE]
- egm review of the Phase 3 review flow (2026-12-24). Fixed: changing grams rescaled from the last rescaled values, so typing "150" digit by digit compounded the error; it now scales from the item as last edited by hand. Clearing grams restores the item; 0 g never rescales. Limits per item: grams 1-5000 (and fibre under 200 g after scaling), kcal 5000, protein 500, carbs 1000, fat 500, each shown on its field, Done disabled while one fails (the server refused such meals, so they could never be saved). Re-analyse asks "Re-analyse this meal?" when any item was edited by hand. Left as is: a nutrient field shows one decimal, so a hand edit stores the rounded value; fibre has no field.

## D-112 Android Back: tabs return to Home, Home needs a second press [USER]
- [USER] (2026-12-24) On Body, Quests or Progress, Back opens Home. On Home, Back shows "Press back again to close the app"; a second Back while that toast shows closes the app. An open quick-add fan closes first. Screens opened on top (Log food, Profile, …) keep normal Back to the screen they came from. Alternatives: Android's default (Back from any tab closes the app), or a timer not tied to the toast.

## D-113 Toasts are solid with a lavender outline [USER]
- [USER] (2026-12-24, on the phone) The glass toast blended into the navy page. It now has a solid `raised` fill, a 1.5 dp lavender outline (80%) and a soft shadow; same palette, size and position. Sheets and dialogs keep the glass panel. Changes D-068's "glass toast". Alternative: a lavender toast with navy text (stronger, but breaks the dark glass look).
- [CLAUDE-CODE] Found while testing D-112 on the phone: with predictive back, each tab's navigator reported "can't pop" after a tab switch, so Android closed the app instead of sending Back to Flutter. The shell rewrites those reports to "handles Back"; the shell test now checks what reaches Android.

## D-114 Phase 8a: Settings screen, reminders, home-screen widgets [USER]
Asked 2026-12-24, after an egm review (design, zoom-out, codebase). **Settings** gets its own screen (`/settings`, gear on Profile): Notifications, Connected apps (Health Connect; watches sync through it, so no separate device integrations), Time zone (device zone only), Privacy and terms, What the AI sees, Delete account, Feedback, Licences, Version, Sign out. Profile keeps body, targets and training. **Reminders** (local, all off by default): meals (lunch and dinner times), workout day (plan days), streak keeper (evening, only if nothing is logged), new week quests (Monday). **Widgets** (v1): Quick log (Workout + Food, resizable 1x1 to 5x3, iOS-quality look), Water (litres today; tapping opens Body), Today (protein, water, streak; no calories left), Streak + quests. **Packages approved**: `flutter_local_notifications`, `home_widget` + Jetpack Glance (Kotlin), `url_launcher`, `package_info_plus`. Built now as Phase 8a, before the Play Store work. Alternatives: Settings only, or reminders and widgets after release; a steps widget (needs background Health Connect reads and a stricter Play review: later); one-tap water from the widget (cut, below).

## D-115 Phase 8a review fixes [CLAUDE-CODE]
From the egm review of the draft (2026-12-24):
- **Account boundary:** sign-out, account deletion and a lost session cancel every reminder and clear widget data, then redraw the widgets. Reminder settings are kept per user id on the device.
- **Scheduling:** each reminder is a dated one-shot for the next 7 days (id from type and date), rebuilt by one idempotent `reschedule()` on start, resume, any log, settings change and time-zone change; logging cancels only today's. A repeating alarm can't skip one day. Inexact, allowed while idle; no exact-alarm permission. Reminders stop by themselves a week after the app was last opened.
- **Copy** is written at scheduling time and shows on the lock screen, so it carries no numbers (no streak length, no food or body figures) and no loss framing: "Log anything today: food, water or a workout." The Monday one says "A new week: see your quests" (quests are made when the app opens, D-016).
- **Cut:** interval water reminders, sleep check-in (Health Connect is read only on open), weekly summary, the Units row (kg · cm only), manual time-zone picking (it would move day boundaries; "use device time zone" instead), Export (requests by email, stated in the privacy policy), Rate (after release).
- **Taps from notifications and widgets** carry a route from an allow-list (`/log-food`, `/log-workout`, `/body`, `/quests`, `/home`); no exported `questfit://` intent filter. The route survives splash and sign-in (a pending route), then opens over Home so Back returns there. No link ever writes data.
- **Water widget** opens Body: a background write would need a second Supabase session in another isolate (refresh-token races can sign the user out) and loses offline taps.
- **Widget data** is pushed by the app from one listener (today's protein, water, targets, streak, quests) with the date and zone; the widget shows "Open QuestFit to update" when its date isn't today and refreshes on a schedule. Weight and calories left never appear on the home screen.
- **Android:** core library desugaring, `RECEIVE_BOOT_COMPLETED` and the plugin's receivers, a monochrome status icon, Compose compiler for Glance. API 31+ gets target and max cell sizes; API 26-30 gets dp minimums (5x3 is not enforced there). No blur in widgets: gradients from drawables, rounded corners (system radius on 31+).
- **Permission:** Android 13+ asks on the first switch turned on; a denied or revoked permission shows the switches off with "Turn on in Android settings".
- **Play Store (Phase 8):** a public account-deletion web page, privacy and terms links in Settings and on sign-in, Health Connect and health-app declarations, a way to report AI output (feedback email), "Not medical advice" in About. "What the AI sees" lists food text and photos, workouts, water, weight and sleep (including Health Connect sleep, D-105), never steps, and names the providers.

## D-116 QuestFit Pro subscription for the AI features [USER]
Asked 2026-12-24. The app stops being fully free: AI features (meal photo and text analysis, workout parsing, AI summaries, AI quest reasons) need **QuestFit Pro**; manual logging, streaks, quests (rule reasons), badges and Progress stay free, with a few free AI tries a week. Prices: India ₹300 / ₹799 / ₹1,399 / ₹2,499 for 1 / 3 / 6 / 12 months; other countries $4.99 / $12.99 / $22.99 / $39.99 (Play converts). Sold through Google Play Billing only (Play's country pricing decides which price a user sees). The developer can grant Pro for free from the backend. Built next as Phase 8b, before reminders and widgets; package `in_app_purchase` approved. Compliance check (`legal:compliance-check`, a checklist, not legal advice): Play Billing required for in-app digital features; paywall must state price, period and auto-renewal and link to Play's subscription centre; refunds follow Play; Indian developer owes reverse-charge GST on Google's fee (CA to confirm); privacy policy, data safety and terms gain purchase records and subscription terms. Alternatives: stay free (AI costs paid by the developer), ads, one-time purchase. Supersedes "Free" in CLAUDE.md's first line.

## D-117 Phase 8b spec after egm review [CLAUDE-CODE]
Three reviewers (design, zoom-out, codebase), 2026-12-24. The reviewed spec:
- **Database.** `entitlements(user_id, source 'play'|'grant', purchase_token unique, base_plan, expires_at, auto_renewing, checked_at)`, primary key `(user_id, source)` so upgrades and grants overwrite one row each. RLS on; app users read only their own row's `source, base_plan, expires_at, auto_renewing` (column grant, no token or note); writes by the service role. **Every new function revokes execute from `public, anon, authenticated`** (Postgres grants PUBLIC by default: revoking only anon/authenticated would let any user call `grant_pro`). `grant_pro(email, days, note)` is security invoker (run in the SQL editor as owner), needs a confirmed email, extends from `greatest(expires_at, now())`; a test checks anon is refused.
- **Quota.** No second counter: `take_ai_quota` gains a window (Pro: today, limit as now; free: last 7 UTC days, sums `count`), under `pg_advisory_xact_lock(user, kind)` so parallel calls can't both pass. `takeQuota` returns `ok | pro_required | limit`; functions answer `fail(402, "pro_required", ...)` or the existing 429, in the existing `{error:{code,message}}` shape. Free quests = 0 (rule fallback). A refused-as-not-food meal (422) still costs its unit, free or Pro (junk input must not be free to retry).
- **verify-purchase.** Reads `subscriptionsv2` and trusts only Google's response: product from `lineItems[].productId`, plan from `offerDetails.basePlanId`, expiry and auto-renew from the matching line item. The token must carry `obfuscatedExternalAccountId` = the user's UUID (set as `applicationUserName` at purchase); when Play omits it (resubscribed in the Play Store), the owner of `linkedPurchaseToken` in our table is used; otherwise "This subscription belongs to another QuestFit account". States other than ACTIVE / IN_GRACE_PERIOD / CANCELED-before-expiry write `expires_at = now()` for a known token. Upsert first, then acknowledge (v1 `purchases.subscriptions.acknowledge`); Play or DB errors are 503 and never downgrade; the app calls `completePurchase` only after a verified answer. Pending (UPI, cash) purchases show "Payment pending" and unlock nothing.
- **Renewals and refunds without real-time notifications (v1).** The server re-checks a Play row with Google when `checked_at` is older than 24 h or `expires_at` has passed, at quota time, so renewals carry on and lapses and refunds end within a day. Real-time notifications later.
- **App.** Paywall `/pro`: what Pro unlocks and what stays free, 4 plans with Play's prices, the full billed price first, the sentence for the selected plan ("₹799 every 3 months. Renews automatically until you cancel in Google Play."), Subscribe, Restore, Terms and Privacy links. Subscribers see "Manage subscription" (Play page) instead of plans; no in-app plan switching in v1. Settings row "QuestFit Pro" (Active until … / Free); Manage stays reachable when a Play subscription is on hold. A 402 opens a sheet "You've used this week's free AI tries" with See Pro and Log by hand. No "tries left" counter in v1.
- **Delete account** cancels a Play subscription's renewal through the Play API first; if that fails it stops and shows the Manage link.
- **Before selling (launch blockers):** paid, capped AI provider keys (the free tiers are ~100 requests a day and Gemini's free tier trains on submissions, KNOWN_ISSUES); release signing with an upload key and its SHA-1 for Google sign-in; the app on the internal testing track.

## D-118 Promote QuestFit Pro to free users, gently [USER] + [CLAUDE-CODE]
- [USER] (2026-12-24) "Market this premium plan to free users." Chosen: all four placements, gentle tone (factual, never blocking a screen, no countdowns or fake urgency); price shown as **"From ₹300 a month"** (the monthly plan), not the yearly per-month figure. The Pro screen gets a hero photo: the running photo from sign-in, framed so the runner's head sits behind the back button.
- Placements (free users only): (1) **Home card** under Today: what Pro adds, "From ₹300 a month", See QuestFit Pro; "Hide for a week" (close button) stores the time on the device. (2) **Note under the AI action** in Log food ("Uses 1 of your 3 free AI meals a week.") and Log workout ("… free AI workouts …"), with the price and a See QuestFit Pro link; Pro users keep the old note. (3) **Progress**: when the free summary is used and there is no summary yet, the slot shows a blurred example (hidden from screen readers), "You've used this week's free summary. It comes back 7 days after you used it." and Unlock with Pro; with a summary already showing, the existing sheet explains instead. (4) **Toast after a free AI log**: "2 free AI meals left this week." / "That was your last free AI meal this week." with See Pro; Log workout appends it to its "Added N rows" toast.
- [CLAUDE-CODE] `take_free_quota` returns the tries left after the one taken (-1 = none), and `analyze-meal` / `parse-workout` add `free_left` for free users (changed before the Phase 8b migration was pushed). Price = the monthly base plan's Play price, so other countries see their currency; no price until Play has the plans (nothing invented). Nothing is promoted while signed out or while the Pro status is unknown (loading, offline, migration not pushed). `PhotoHeader` gained `alignment` and `zoom` for framing.
- Alternatives: a full-screen Pro page after onboarding and weekly (rejected: pushy, against the no-pressure rules); "From ₹208 a month" (yearly ÷ 12; reads cheaper but is billed ₹2,499 upfront).

## D-119 Support email; Pro review fixes [USER] + [CLAUDE-CODE]
- [USER] (2026-12-24) Support address: **aryansrivastava.work@gmail.com**. Settings > About gets "Send feedback", which opens a mail with the subject "QuestFit feedback (version)"; with no mail app a toast shows the address.
- [CLAUDE-CODE] From /ponytail-review and the impeccable audit of Phase 8b:
  - Purchases: the app calls `restorePurchases` once per signed-in user per launch. Android only re-sends an unconfirmed purchase when asked, so a purchase the server missed (offline, app killed, UPI finishing later, signed out) would otherwise never be acknowledged and Google refunds it after 3 days.
  - `delete-account` cancels any stored Play token, not only rows marked auto-renewing (that flag can be a day old; a sub on hold can recover and charge). Split into `handler.ts` with a test.
  - `refund_free_quota` refunds from the newest used row of the last 2 UTC days (a call across midnight UTC refunded nothing).
  - The Progress teaser shows only to free users (it stayed after subscribing from it). A lapsed Play row reads "has ended or is on hold" instead of "payment problem". Per-month plan prices drop paise ("₹266 a month"). Sign out and Delete show progress and disable both buttons; Sign out errors show a toast. Unused `ProStatus.playActive` removed.
  - Not done: telling the user when the next free try returns (needs the server to return it; KNOWN_ISSUES "free-tries counter").

## D-120 Release signing from key.properties [CLAUDE-CODE]
- `android/app/build.gradle.kts` reads `android/key.properties` (git-ignored with `*.jks`/`*.keystore`) into a `release` signing config; when the file is missing, release falls back to the debug key so local release runs keep working.
- Alternatives: environment variables (harder on Windows for a one-person project); Play-generated upload key only (still needs a local upload key).

## D-121 Security review fixes after the 8b commit [CLAUDE-CODE]
- security-guidance flagged two issues in `370aeea`:
  - Free tries fell back to the user id when there was no Google identity, so accounts made through the Auth API (email) would each get fresh tries. Now no Google identity = no free tries (402); Pro and grants are unaffected. The user also turns off the Email, Phone and Anonymous providers (SETUP 12b).
  - A Play API network error could carry the request URL (which holds the purchase token) into the logs. `play.ts` now rethrows a constant message.

## D-122 Policy pages and Play Console answers drafted [CLAUDE-CODE]
- `docs/legal/`: `privacy.md`, `terms.md` and `delete-account.md` (for the user to host at questfit.aryansrivastava.dev/privacy, /terms, /delete-account) and `data-safety.md` (Data safety, Health apps and Data deletion answers for Play Console), written from the code as of 2026-12-24.
- Placeholders the user fills in: legal name, Supabase region, the OpenAI-compatible provider and its data use, effective date. Not legal advice (Phase 8 compliance checklist applies).
- The OpenAI-compatible provider is Groq (user, 2026-12-24); the policy and Settings > What the AI sees name it. Groq: no retention except temporary logs up to 30 days, no training (its docs); the Gemini free-tier sentence goes when the paid key lands.
- Health Connect Limited Use sentence included as Play requires; Supabase and AI providers are declared as service providers (not "sharing").

## D-123 Phase 8a reminders and widgets as built [CLAUDE-CODE]
- **Reminders (5 switches, all off):** Lunch 13:00, Dinner 20:00, Workout days 18:00 (plan weekdays only), Evening check-in 21:00, New week quests Monday 09:00; each time is editable (tap the row). Today's is skipped when done: a meal in the 2 hours before a meal reminder, a workout on a workout day, anything logged before the check-in. Copy: "Add your lunch when you have a moment.", "Your plan has a session today.", "Log anything today: food, water or a workout.", "A new week: see your quests." (no numbers). Settings are JSON in SharedPreferences under `reminders_<uid>`.
- **Scheduling:** `reminderSync` (keepAlive, watched by the signed-in shell) re-plans on settings, zone, plan, log (via the game state) and resume; it cancels all and schedules the plan, serially, so an older run can't re-add what a newer one dropped. IDs are `kind*10 + day offset` (rebuilt each run). Pure planner `planReminders` is unit-tested.
- **Boundary:** `app.dart` listens to the auth session; whenever it is signed out (sign-out, delete, lost session) it cancels every reminder and clears widget data. Cancels, schedules and widget pushes each run through one queue; a queued schedule or push re-checks that the signed-in user is still the one its data was read for, and runs wait while the game state or meals reload (the old account's value is still visible then) (security review, 2026-12-24).
- **Taps:** one `pendingRoute` (ValueNotifier) filled by notification taps (also cold start) and widget taps (`questfit://app/<route>` via `HomeWidget.launches`); `GameListener` in the shell opens it: `/log-*` pushed over Home, tabs switched to.
- **Widgets:** Glance in `android/.../Widgets.kt`, one data push (`widgetSync`) from the game state and targets: protein, water, targets, streak, this week's quests (`title|done|fraction`), day and zone. Stale (not today in the stored zone) or signed out shows a short message instead of numbers. Hourly `updatePeriodMillis` re-checks the date. Background raised to deep navy so secondary text keeps 4.5:1 (the purple gradient start would not).
- **Widget set changed after the phone test (user, 2026-12-24):** Quick log, Water, Today, **Meals** (today's meals, Add meal; names and times only, no calories, since the home screen is visible to others) and a **Workout calendar** (this month, days with a workout marked; opens Progress, so `/progress` joins the allow-list). Streak and quests dropped. The game state now loads at least the whole month so the calendar has every day.
- **Time picker:** a scroll wheel (Cupertino, 5-minute steps) in the glass sheet, not the Material clock dial (user).
- **Sync listeners live at the app root** (`ref.listen` in `app.dart`): Riverpod 3 pauses listeners on hidden routes, and the tab shell is hidden under Settings, so changes made there reached the scheduler only on Back.
- **`flutter_local_notifications` pinned to 22.3.3**, not 23.x: 23 needs compileSdk 37 and AGP 9.1.1, and the app is on AGP 9.0.1 / SDK 36. Same API. Upgrade together with the next AGP bump. Alternatives: bump AGP and compileSdk now (wider change for one plugin).
