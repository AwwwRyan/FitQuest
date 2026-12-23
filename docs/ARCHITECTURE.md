# Architecture

## Layout
```
lib/
  main.dart, app.dart          entry; Supabase init only when configured
  core/                        env, theme, router, time, dictation, shell, shared widgets
    widgets/glass.dart, glass_kit.dart   glass controls, cards, sheets, dialogs, toasts (D-068)
  features/<feature>/{data,domain,presentation}
    auth      Google sign-in + session provider
    profile   Profile model, target calculator (pure), repository, form screen
    home, body, quests, progress, workout, food   screens (placeholders beyond Phase 1)
supabase/migrations/           SQL, applied in order
docs/                          all project docs
test/                          unit, widget and accessibility tests
```

## State and data flow
- Riverpod with code generation. `authSessionProvider` (stream of Supabase session) -> `profileProvider` and `latestWeightProvider` (fetch from Postgres through `ProfileRepository`) -> `targetsProvider` (derived on read with `calculateTargets`, never stored, D-037).
- go_router redirects on auth and profile state: signed out -> `/sign-in`; signed in without profile -> `/onboarding`; otherwise the tab shell (`StatefulShellRoute`, four branches). `/log-workout`, `/log-food`, `/plan` and `/profile` sit above the shell.
- The device talks to Supabase with the publishable key; every table has RLS so a user only sees their own rows. All AI will go through Edge Functions (Phase 2), never from the device.

- Workout: `workoutRepositoryProvider`, `recentWorkoutsProvider`, `planDaysProvider` (weekly plan rows). The exercise library and built-in plans are constants in `workout/domain/exercises.dart`. Log workout keeps the session as one list of entries; picking, a plan day and AI parsing all append to it. `core/dictation.dart`: `Dictation` (keeps listening across pauses) and `Transcript` (keeps each finished speech chunk).
- `core/dictation.dart`: one helper for continuous speech-to-text (restart after each system pause, stop on Stop / 2 min / background), used by Log workout and Log food.

## Time
Each profile stores an IANA timezone (D-006). `todayIn(zone)` gives the user's local date for age, day boundaries and the Monday quest reset.

## Health Connect (Phase 5, planned, egm-reviewed)
Read-only (D-015) through `health` 13.3.2 (carp.dk, pinned; 14.0.0 needs compileSdk 37, which this AGP does not support yet). `MainActivity` becomes a `FlutterFragmentActivity` (needed for the permission dialog); Google sign-in, image picker and speech are retested after.
- **Manifest:** `android.permission.health.READ_STEPS`, `READ_ACTIVE_CALORIES_BURNED`, `READ_SLEEP`, `READ_EXERCISE`, `READ_DISTANCE` (plus any the pinned package needs for sessions); `<queries>` for `com.google.android.apps.healthdata`; the `ACTION_SHOW_PERMISSIONS_RATIONALE` intent filter (Android 13 and older) and the `VIEW_PERMISSION_USAGE` / `HEALTH_PERMISSIONS` activity-alias (Android 14+). Until the Phase 8 privacy page exists, both open the app at a short "What QuestFit reads and stores" sheet.
- **States:** unsupported (Android 8, below API 28: Activity card and Profile row hidden) · needs install or update (button opens the Play Store) · not connected (explanation + Connect) · partial (missing metric shows "—" plus "Allow more access") · dialog no longer shows after repeated denials ("Open Health Connect settings"). Re-checked on app resume.
- **Account binding:** the user id that tapped Connect is stored on the device. Sync runs only when it matches the signed-in user, so a second account on the same phone never receives the first person's data. Connected = that match + at least one read permission granted. Sign-out clears it.
- **Sync** (`lib/features/body/data/health_sync.dart`): after sign-in and profile load, once per app process, on resume after a new permission, and on pull-to-refresh on Body; one sync at a time; silent on failure except pull-to-refresh (toast). Always the last 30 days in the profile time zone (covers D-015's backfill, late watch data and permissions granted later). Per day (one call per profile-zone day, so DST days are right): `getHealthIntervalDataFromTypes([STEPS, ACTIVE_ENERGY_BURNED], interval = the day's length)`, which are Health Connect aggregates over the user's app priority list (overlapping apps counted once). A type without permission throws `permissionDenied` and is skipped for that type only. Rounded, clamped to the column ranges, written by the rule in DATABASE (only values read, above 0).
- **Sleep prefill:** when Body opens and today has no saved night, read sessions from yesterday 12:00 to now (profile time zone), keep those ending today that last 3-16 h, take the longest; it fills Bed and Woke. A saved night always wins over Health Connect.
- **Sessions:** today's sessions (start inside `dayRangeUtc`) are read live. Mapping: running and treadmill -> `run`, walking -> `walk`, biking and stationary -> `cycling`, rowing machine -> `rowing machine`, elliptical -> `elliptical`, pool or open-water swimming -> `swim`, hiking -> `hike`, stair climbing -> `stair climbing` (`sessionExercise` in `body/domain/body.dart`). Strength, yoga and any other type show without the chip, so nothing is guessed. "Add as workout" opens Log workout through the route's `extra` with one cardio row (`distance_km` = metres / 1000 to 2 decimals, null if it rounds to 0, taken from the session's own source; `duration_s` = end - start, clamped 1-172800), `performedAt` = session start and `source_id` = the session id.
- Phase 5 sends nothing from Health Connect to any AI call; targets and calorie maths never read it. Whether Phase 7's summary may use saved sleep is decided in Phase 7 (with the Play Health Connect policy check).
- Phase 8 notes: Play Health apps declaration, privacy policy, Data safety entry (steps, active kcal and sleep are stored on the server).

## Config
Defaults in `lib/core/env.dart`, overridable with `--dart-define` (D-046, D-041). See SETUP.md.
