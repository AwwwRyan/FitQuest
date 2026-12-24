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
- Phase 5 sends nothing from Health Connect to any AI call; targets and calorie maths never read it. Phase 7's AI summary may use saved sleep, including nights prefilled from Health Connect (D-105); never steps or active calories.
- Phase 8 notes: Play Health apps declaration, privacy policy, Data safety entry (steps, active kcal and sleep are stored on the server).

## Config
Defaults in `lib/core/env.dart`, overridable with `--dart-define` (D-046, D-041). See SETUP.md.

## Gamification (Phase 6, planned, egm-reviewed)
`lib/features/quests/{data,domain,presentation}`.
- **Domain (pure, unit-tested):** `replayStreak`, `questProgress` (count, `completedOn`), `prStats` (fold of `newPrs` over history), `newBadges` (keys whose rule is met and not yet earned), quest titles from `kind` + `target`, the badge catalogue (key, name, mark, family, how to earn).
- **Data:** `QuestRepository`: `log_days`, `day_totals` RPCs; quests of the last 5 weeks plus every completed quest; badges; workout history as pages of `workouts` with embedded entries ordered by `performed_at, created_at, id` (so a workout is never split across pages) and, for the bench badge, weight entries from 30 days before the first bench workout, also paged (only while a PR/running/bench badge is unearned); `markDone(week, slot, day)` (returns whether a row changed); `award(keys, day)` (insert, ignore duplicates); `generate(targets)` (invokes `weekly-quests`).
- **State:** one `gamificationProvider` (async). It watches the profile, targets, workout count and the log providers the save and delete flows already invalidate (meals, workouts, water, sleep, weight) and `healthAutoSyncProvider` (which is invalidated on app resume, so a resumed app syncs again), and it is invalidated on app resume when the local date has changed. A load: `log_days` + `day_totals` (5 weeks) + quests + badges in parallel (+ history while needed; the cache is dropped whenever the workout providers are invalidated, so an edited set counts); then it applies new completions in memory, replays the streak with them and computes new badges from that, and writes completions and badges; then, only if every write succeeded, this week has no quests, the targets future has resolved without error and this (user, `week_start`) has not been tried in this process, it calls `generate()` and reruns the load once (mid-week quests may already be met). A failed `generate()` (offline, not deployed) does not fail the provider: streak and badges show, quests show the Retry state; Retry clears the tried week. A failed RPC fails the provider: Home's chip and Profile's stats show "—", Quests shows the error with Retry. One load in flight at a time (a new trigger while loading reruns once after).
- Returns `Gamification { streak, best, held, frozenDays, quests (with progress), badges, newlyEarned, newlyDone }`.
- **Toasts:** the shell listens and shows one toast per newly completed quest ("Quest done: Train on 4 days. Freeze earned.") and per new badge; more than 2 new badges in one load = one toast "3 badges earned. See them in Quests." TalkBack reads toasts (live region).
- Home's streak chip and weekly quest card, Profile's streak and badges stats and the Quests screen read the same provider. Cost per load: 4 small requests (+ history pages only while those badges are unearned); writes only when something new happened.

## Reminders and widgets (Phase 8a, D-115, D-123)
- `lib/features/reminders`: pure planner (`domain/reminders.dart`) and `reminderSync` (cancel all, schedule the next 7 days). `lib/features/widgets/data/widget_sync.dart` pushes today's numbers to the Glance widgets in `android/app/src/main/kotlin/.../Widgets.kt`.
- Both are watched by the signed-in shell (`router.dart`), next to the Play purchase listener; `app.dart` clears both whenever the session is gone.
- `lib/core/launch_route.dart`: the allow-list and the pending route that notification and widget taps fill; `GameListener` opens it.

## Progress (Phase 7)
Edge Functions `weekly-quests` and `progress-summary` keep their logic in `handler.ts` (`handle(req, deps)`, with the admin client, the caller's client and the AI call in `deps`); `index.ts` only serves it, so tests can pass fakes.

`lib/features/progress/{data,domain,presentation}`.
- **Domain (pure, tested):** `periodFor(range, today)` and its comparison period, bucket labels, tile maths, grid layouts (month, 12 weeks, year), food buckets. Reuses `DayTotal` (quests domain) and `liftBests` / `RunBests` (workout domain).
- **Data:** `ProgressRepository`: `day_totals` for a period, weight entries around a period, the cached summary row, `summarise(range, targets)` (invokes `progress-summary`). Workout history for PRs reuses `QuestRepository.history`.
- **State:** `progressRangeProvider` (Week by default), `progressDaysProvider` (one load when Progress opens: `day_totals` from the earliest day any range, comparison or grid shows, in 400-day calls, plus weights; refreshed by the same log providers as gamification), `progressProvider(range)` (cuts the period, comparison and grid out of that load, so a range switch makes no network call), `workoutDaysProvider` (the grid's year of days, refreshed when workouts change), `prsProvider` (history fold, cached by the recent-workouts list), `summaryProvider(range)`.
- **Share:** the share card is painted off-screen (positioned outside the viewport, not in an `Offstage`, which never paints) in a `RepaintBoundary`, turned into PNG bytes and shared with `share_plus` (13.3.1, pinned; approved D-095). share_plus writes the bytes to a temporary file in the app cache for the share sheet; nothing goes to shared storage.
- **Refresh:** Progress providers watch the same log providers as gamification; `GameListener` also invalidates `progressDaysProvider` on resume after a date change. A failed summary read shows no summary; the rest of the screen still loads.
