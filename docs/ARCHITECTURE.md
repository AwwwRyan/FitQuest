# Architecture

## Layout
```
lib/
  main.dart, app.dart          entry; Supabase init only when configured
  core/                        env, theme, router, time, shell, shared widgets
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
- go_router redirects on auth and profile state: signed out -> `/sign-in`; signed in without profile -> `/onboarding`; otherwise the tab shell (`StatefulShellRoute`, four branches). `/log-workout`, `/log-food` and `/profile` sit above the shell.
- The device talks to Supabase with the publishable key; every table has RLS so a user only sees their own rows. All AI will go through Edge Functions (Phase 2), never from the device.

## Time
Each profile stores an IANA timezone (D-006). `todayIn(zone)` gives the user's local date for age, day boundaries and the Monday quest reset.

## Config
Defaults in `lib/core/env.dart`, overridable with `--dart-define` (D-046, D-041). See SETUP.md.
