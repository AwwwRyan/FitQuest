# Setup (every manual step)

Nothing here is automated. Do the steps in order. Keys you paste into commands are not secrets (see "What is secret" at the end).

## 0. Tools you need
- Flutter (installed at `E:\Flutter\flutter`), Android SDK + an emulator or a phone with USB debugging, JDK 21.
- A Google account and a Supabase account (free tier is enough).

## 1. Create the Supabase project
1. Go to https://supabase.com, sign in, **New project**. Pick a name (e.g. `questfit`), a strong database password (save it in a password manager, never in the repo), and the region closest to your users.
2. Wait about two minutes until the project is ready.
3. **Project Settings -> API**: copy the **Project URL** and the **Publishable key** (a legacy `anon` key also works). Never use the `secret` / `service_role` key in the app; the app refuses to start with one.
4. Apply the database migration. Easiest: **SQL Editor -> New query**, paste the contents of `supabase/migrations/20261218000000_profiles_and_weight.sql`, **Run**. (Later phases switch to the Supabase CLI: `supabase link` then `supabase db push`.)
5. Check: **Table Editor** shows `profiles` and `weight_entries` with a "RLS enabled" badge.

## 2. Create the Google Cloud project and OAuth clients
1. Go to https://console.cloud.google.com, create a project (e.g. `questfit`).
2. **Google Auth Platform -> Branding** (formerly "OAuth consent screen"): app name `QuestFit`, your support email, and your developer contact email. Audience: **External**. While testing, add your own Google account (and friends) under **Audience -> Test users**. Before the public release, publish the app (Phase 8).
3. **Google Auth Platform -> Clients -> Create client -> Web application**. Name it `questfit-web`. No redirect URIs are needed for native sign-in. Copy the **Client ID**. This is your `GOOGLE_WEB_CLIENT_ID`. Also copy the **Client secret** (only Supabase needs it).
4. Get your SHA-1 fingerprints.
   - Debug key (local testing): in a terminal run
     `keytool -list -v -keystore "%USERPROFILE%\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android`
     and copy the `SHA1:` line.
   - Release key (Play Store): created in Phase 8. When Play App Signing is on, also add the SHA-1 shown in Play Console -> **App integrity**. Add both to Google Cloud.
5. **Clients -> Create client -> Android**. Name `questfit-android-debug`, package name `dev.aryansrivastava.questfit`, paste the debug SHA-1. Repeat later for release (`questfit-android-release`). Copy each Android client ID.

## 3. Turn on Google in Supabase
1. Supabase dashboard -> **Authentication -> Sign In / Providers -> Google**.
2. Enable it. **Client IDs**: paste the Web client ID, then a comma, then each Android client ID (debug, release). **Client secret**: paste the Web client secret.
3. Leave **Skip nonce checks** OFF (the Android flow does not need it; turn it on only if sign-in fails with a nonce error and tell Claude so it can be logged in KNOWN_ISSUES).
4. Save.

## 4. Run the app
`flutter run`. The development project's Supabase URL, publishable key and Google Web client ID are the defaults in `lib/core/env.dart` (D-046), so no flags are needed. To use different values (for example a separate production project), override them: `flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=... --dart-define=GOOGLE_WEB_CLIENT_ID=...`. If you set up your own project from scratch, edit those three defaults.

## 5. Check it works
Sign in with Google -> fill the profile form -> Home shows your calorie target. In Supabase **Table Editor**, `profiles` and `weight_entries` each have one row for you.

## 6. Troubleshooting
- "Couldn't sign you in" immediately: SHA-1 or package name in the Android client does not match the build you are running (debug vs release), or the Android client ID is missing from the Supabase Client IDs list.
- Sign-in dialog shows but then fails with a token error: the `GOOGLE_WEB_CLIENT_ID` is not the **Web** client, or it is not in the Supabase Client IDs list.
- "Access blocked" from Google: your account is not a test user yet (step 2.2).

## What is secret
- NOT secret (safe in the code defaults or `--dart-define`): Supabase URL, publishable/anon key, Google Web client ID. RLS protects the data.
- SECRET (never in the repo or app): Supabase `secret` / `service_role` key, database password, Google client secret, any AI provider keys (Phase 2, stored as Edge Function secrets).

## Later phases
Edge Function secrets, AI provider keys, privacy policy hosting at `questfit.aryansrivastava.dev/privacy` (DNS record + Vercel or GitHub Pages), Play Console and data-safety steps are added here in the phase that needs them.

## 7. Backend (Phase 2): CLI, database, functions
Done once, by you, so no token passes through chat. Run these in a terminal in the repo (the CLI is run with `npx`, nothing is installed in the app):
1. `npx supabase login` (opens a browser).
2. `npx supabase link --project-ref utvjanujhmmktjimvcno`. Enter the database password if asked (never paste it into chat).
3. `npx supabase db push --remote` applies `supabase/migrations/*` to your hosted project. The newer CLI defaults to the local Docker stack, so without `--remote` it fails with "connection refused" on 127.0.0.1:54322. If any later command says it targets the local stack, add `--remote`.
4. Create a free key at aistudio.google.com/apikey (no card), then `npx supabase secrets set GEMINI_API_KEY=<your key>` (optional: `MEAL_MODEL=...`, `WORKOUT_MODEL=...` if Google renames a model). Use a key from a project without billing so it stays free.
5. Text requests on an OpenAI-compatible API (D-081): `npx supabase secrets set OPENAI_API_KEY=<key> OPENAI_BASE_URL=<base URL ending in /v1>` (optional `OPENAI_WORKOUT_MODEL`, `OPENAI_MEAL_MODEL`; default `gpt-oss-20b`), then `npx supabase functions deploy parse-workout analyze-meal`. Photos still use Gemini (step 4). Unset `OPENAI_API_KEY` to send everything to Gemini again.
5. The free tier is the cost cap (requests fail instead of billing). In Supabase Authentication, turn on email confirmation or captcha before any public launch.
6. `npx supabase functions deploy analyze-meal parse-workout delete-account`.
7. Check: Dashboard -> Table Editor shows `meals`, `meal_items`, `workouts`, `workout_entries`, `ai_usage`; Storage shows a private `meal-photos` bucket; Edge Functions lists three functions.
Tests: `npx deno test --allow-env supabase/functions` (checks the reply validators).

## 8. Phase 5: body tables, avatar bucket, Health Connect
1. Push the migration (water, sleep, activity tables, `workouts.source_id`, avatar bucket):
   `npx supabase db push --remote`
2. Redeploy account deletion so it also removes the avatar:
   `npx supabase functions deploy delete-account`
3. Health Connect on the phone: Android 9 or newer. On Android 13 and older it is a separate app from the Play Store (the app offers to install it); on Android 14+ it is built into Settings. Nothing to configure on the server.
4. Before the Play Store release (Phase 8): fill in the Play Console Health apps declaration and the Data safety form (steps, active calories and sleep are stored on the server).

## 9. Phase 6: quests and badges
1. Push the migration (`quests`, `badges`, quota kind `quests`, `log_days`, `day_totals`, `qf_user_zone`):
   `npx supabase db push --remote`
2. Deploy the quest function (uses the same AI secrets as `parse-workout`; no new secret):
   `npx supabase functions deploy weekly-quests`
3. Order matters: migration, then function, then the app. Until both are live the Quests tab shows "Couldn't load this week's quests" with Retry; the streak and badges still work once the migration is in.

## 10. Phase 7: Progress and the AI summary
1. Push the migration (`summaries`, read-only for the app):
   `npx supabase db push --remote`
2. Deploy the summary function (same AI secrets as `parse-workout`; no new secret), and redeploy `weekly-quests` for the steps fix (D-105):
   `npx supabase functions deploy progress-summary weekly-quests`
3. Until the function is live, Progress works fully except the AI button, which shows the server error as a toast.

## 11. Dev only: dummy history for testing Progress
1. Supabase dashboard > SQL editor. Paste `supabase/dev/seed_dummy.sql`, replace `YOUR_EMAIL_HERE` with your account's email, run. It adds workouts, meals, water, sleep and weight from 15 Nov 2025 to 18 Dec 2026 in your profile time zone, every row marked.
2. Reopen the app (or pull it back from the background) so Progress and the game state reload. Badges the dummy data earns are saved like real ones.
3. To remove it: paste `supabase/dev/clear_dummy.sql`, set the email, run. It deletes only the marked rows, plus badges and AI summaries created since the seed ran; real badges come back on the app's next load.
Never run these on an account a real user depends on.

## 12. Next deploy (bench rerun done 2026-12-24, D-083)
1. Install the new app build on the phone first (it saves exercise names merged, D-109).
2. Push the name migration: `npx supabase db push --remote` (`20261228000000_exercise_name_key.sql`; rewrites plural names in your workouts and plan).
3. Set the models from the bench (D-083): `npx supabase secrets set OPENAI_MEAL_MODEL=openai/gpt-oss-120b OPENAI_WORKOUT_MODEL=openai/gpt-oss-20b`. **Don't deploy the functions yet:** they now include the Pro gate, so first set `FREE_TRIES_KEY` and push the Phase 8b migration (section 13 steps 5-6), then deploy everything once: `npx supabase functions deploy weekly-quests progress-summary analyze-meal parse-workout delete-account verify-purchase`.
4. Check: Personal records shows one "Calf Raise" row; a new week's quest with last week 0 reads "A fresh start this week: …".

## 12b. After the D-121 security fix (2026-12-24)
1. Redeploy all six functions (shared code changed): `npx supabase functions deploy weekly-quests progress-summary analyze-meal parse-workout delete-account verify-purchase`
2. Supabase dashboard > Authentication > Sign In / Providers: turn **off** Email, Phone and Anonymous. The app only uses Google; the others would let accounts be made through the Auth API (they now get no free AI tries anyway).

## 13. QuestFit Pro (Phase 8b, D-116, D-117)
Before selling Pro (launch blockers, D-117): paid and capped AI provider keys; release signing; the app on a testing track.
1. **Release signing.** Create an upload key once (`keytool -genkey -v -keystore %USERPROFILE%\questfit-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`), keep it and its passwords out of the repo (back them up). Add its SHA-1 (`keytool -list -v -keystore ... -alias upload`) to the Android OAuth client in Google Cloud, and later Play's app-signing SHA-1 too. The build is wired (D-120): create `android/key.properties` (git-ignored, never commit it) with
   ```
   storeFile=C:/Users/<you>/questfit-upload.jks
   storePassword=...
   keyAlias=upload
   keyPassword=...
   ```
   Then `flutter build appbundle --release` gives `build/app/outputs/bundle/release/app-release.aab` for Play. Without the file, release builds fall back to the debug key (fine for `flutter run --release`, refused by Play).
2. **Play Console.** Create the app (package `dev.aryansrivastava.questfit`, D-032 still to confirm), upload a release build to **Internal testing**, add yourself as a tester and a **License tester** (Setup > License testing).
3. **Subscription.** Monetize > Subscriptions > Create `questfit_pro`. Add 4 auto-renewing base plans with these IDs and prices: `monthly` (1 month) ₹300 / $4.99, `quarterly` (3 months) ₹799 / $12.99, `halfyear` (6 months) ₹1,399 / $22.99, `yearly` (1 year) ₹2,499 / $39.99. Set India in INR, let Play convert the rest from USD. No free trial. Grace period and account hold: on. Activate.
4. **Service account.** Google Cloud > IAM > Service accounts > create `questfit-play`, create a JSON key. Play Console > Users and permissions > invite its email with "View financial data" and "Manage orders and subscriptions". Then `npx supabase secrets set PLAY_SERVICE_ACCOUNT="$(cat questfit-play.json)"` from a terminal (never paste it into chat), and delete the local JSON file.
5. **Free-try key.** `npx supabase secrets set FREE_TRIES_KEY=<64 random hex>` (e.g. from `openssl rand -hex 32`). Never change it later: changing it resets everyone's free tries.
6. **Deploy.** `npx supabase db push --remote` (`20261229000000_phase8b_pro.sql`), then `npx supabase functions deploy verify-purchase analyze-meal parse-workout progress-summary weekly-quests delete-account`. Until `FREE_TRIES_KEY` is set, free users' AI calls fail with a server error.
7. **Give someone Pro.** Supabase > SQL editor: `select public.grant_pro('their@email.com', 30, 'why');` (days 1-3660; extends an existing grant). End it early: `update public.entitlements set expires_at = now() where source = 'grant' and user_id = (select id from auth.users where email = 'their@email.com');`
8. **Test.** With a license tester account on the phone: Settings > QuestFit Pro > pick a plan > Subscribe (test cards renew every few minutes). Check Settings shows "Pro until …", AI works past 3 meals, Manage subscription opens Play; cancel in Play and check Pro ends at the period end.

## 14. Reminders and widgets (Phase 8a, D-123)
Nothing to deploy. On the phone: Settings > Reminders to turn reminders on (allow notifications when Android asks). Widgets: long-press the home screen > Widgets > QuestFit. If reminders never arrive on a phone with aggressive battery saving, set QuestFit's battery use to "Unrestricted" (Android settings > Apps > QuestFit > Battery); the reminders are inexact by design and may arrive a few minutes late.
