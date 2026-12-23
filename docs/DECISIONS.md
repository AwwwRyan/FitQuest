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
Phase 1: flutter_riverpod, riverpod_annotation, go_router, freezed_annotation, json_annotation, supabase_flutter, google_sign_in, intl, timezone, flutter_timezone (dev: build_runner, riverpod_generator, freezed, json_serializable). fl_chart, image_picker, flutter_image_compress, speech_to_text and `health` arrive later. All versions pinned exactly in pubspec.yaml.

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
