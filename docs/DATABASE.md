# Database

Migrations live in `supabase/migrations/` and are applied in filename order. RLS is on every table; policies are scoped `to authenticated` and compare the owner column with `(select auth.uid())`. Phase 2 reviews and extends this (D-038).

## `20261218000000_profiles_and_weight.sql` (Phase 1)

### `profiles` (one row per user)
| column | type | notes |
|---|---|---|
| id | uuid PK | references auth.users, cascade delete |
| display_name | text | 1-60 chars |
| sex | text | `male` or `female` (D-036) |
| date_of_birth | date | not in the future |
| height_cm | numeric(5,1) | 100-250 |
| activity_level | text | sedentary, light, moderate, active, very_active |
| goal | text | lose, maintain, gain |
| timezone | text | IANA name (D-006) |
| created_at, updated_at | timestamptz | `updated_at` set by the app on save (no trigger yet) |

Policies: select, insert, update own row. No delete policy; account deletion removes the auth user and cascades (Phase 8).

### `weight_entries` (any number, any time, D-027)
| column | type | notes |
|---|---|---|
| id | uuid PK | default gen_random_uuid() |
| user_id | uuid | references auth.users, cascade delete |
| weight_kg | numeric(5,1) | 30-300 |
| measured_at | timestamptz | user-chosen time, default now() |
| created_at | timestamptz | tie-breaker |

Index `(user_id, measured_at desc, created_at desc)`. Latest weight = first row in that order (D-026). Policies: select, insert, update, delete own rows.

## Social-friendly
Everything is keyed by `user_id` / `id = auth.uid()`, so friends, leaderboards and group quests can be added later with new link tables and extra read policies without changing these tables.

## `20261223000000_phase2_food_workouts_ai.sql` (Phase 2)

Same RLS pattern. Child tables carry `user_id` and a composite foreign key `(parent_id, user_id)` to the parent, so nobody can attach rows to another user's meal or workout. Water, sleep, quests, badges and summaries are added by the phase that builds them.

### `meals` / `meal_items` (D-012)
`meals`: `id`, `user_id`, `eaten_at`, `note` (500), `photo_path` (null or exactly `{user_id}/{id}.jpg`, enforced by a check), `ai_provider`, `ai_model`, `ai_raw jsonb`, `created_at`. `meal_items`: `meal_id`, `user_id`, `position`, `name`, `quantity_description`, `grams`, `kcal`, `protein_g`, `carbs_g`, `fat_g`, `fiber_g`, `confidence` (low/medium/high), `edited` (stops proportional rescaling). Numeric bounds are check constraints. Deleting a meal deletes its items; deleting its photo is Q-007. The app saves a meal from the function's reply, so `ai_*` columns are written by the client and describe the user's own data only.

### `workouts` / `workout_entries` (D-013)
`workouts`: `performed_at`, `title`, `raw_text` (2000), `ai_provider`, `ai_model`. `workout_entries`: one row per strength set or cardio effort: `kind`, `exercise`, generated `exercise_key = lower(btrim(exercise))` (PR grouping). Since D-109 the app saves `exercise` already merged (plural to singular); migration `20261228000000_exercise_name_key.sql` rewrote older rows and `plan_days.exercises` with the same rule, `reps`, `weight_kg`, `distance_km`, `duration_s`. A check enforces strength = reps and weight, cardio = distance or duration.

### `ai_usage` and `take_ai_quota` (D-019, D-061)
`ai_usage(user_id, day, kind, count)`, RLS on with no policies and all grants revoked from `anon` and `authenticated`. `take_ai_quota(user, kind, limit)` is `security definer`, executable only by `service_role`, increments atomically and returns false at the limit; `refund_ai_quota` gives one back. The four user tables have explicit grants (none for `anon`), and `ai_raw`, `ai_provider` and `ai_model` have size checks. Storage insert/update also require the name to be `{uid}/{uuid}.jpg`. The day is the UTC date (migration `20261223010000`); the profile time zone is user-editable, so it can't key a limit. The limit resets at 05:30 in India.

### Storage: `meal-photos`
Private, JPEG only, 5 MB. Policies on `storage.objects` allow select/insert/update/delete only where the first folder is `auth.uid()`. The Edge Function reads photos with the service role after checking the path is `{caller}/{uuid}.jpg`.

## `20261224000000_workout_templates.sql` (Phase 4)
`workout_templates`: `title` (1-60), `raw_text` (1-2000), `user_id` -> auth.users on delete cascade. RLS: select/insert/update/delete own rows only; anon has no access.

## `20261224010000_plan_days.sql` (Phase 4b, D-070)
`plan_days`: primary key `(user_id, weekday)`, `weekday` 1-7 (ISO, Mon=1), `title` 1-40 chars, `exercises text[]` with 1-15 names of 1-80 chars each (checked by the immutable helper `qf_names_ok(text[])`, which never returns null and trims before measuring; `search_path` fixed), `updated_at`. RLS own rows only (select/insert/update/delete), anon revoked. A rest day has no row. Choosing a built-in plan upserts its days, then deletes the other weekdays (D-072). Names are stored lowercase.

## Phase 5 (planned, egm-reviewed): `20261225000000_phase5_body_avatar.sql`
One migration. Same RLS pattern as above: `user_id` -> auth.users on delete cascade, select/insert/update/delete own rows only, explicit grants to `authenticated`, anon revoked. Order: user pushes the migration, deploys `delete-account`, then the app ships.
- `water_entries`: `id`, `ml int not null` (1-5000), `logged_at timestamptz not null default now()`; index `(user_id, logged_at)`. Today = `logged_at` inside the profile-timezone day (`dayRangeUtc`, as meals). Undo deletes the row (D-087). No offline queue.
- `sleep_entries`: primary key `(user_id, day)`; `day date` = the wake-up date in the profile time zone (D-088); `bed_at`, `wake_at timestamptz not null`, `wake_at > bed_at`, at most 16 h apart; `rested smallint` 1-5, nullable. One night per day; saving again replaces it (upsert). Naps are not tracked. No `source` column: nothing reads it.
- `activity_days`: primary key `(user_id, day)`; `steps int` (0-200000) and `active_kcal int` (0-20000), each nullable. Written only by the app's Health Connect sync, which sends only the columns it read successfully with a value above 0 (a revoked permission or failed read never overwrites stored history). Never read by calorie or target code (D-015).
- `workouts.source_id text` (nullable, 1-200 chars) with `unique (user_id, source_id)`: the Health Connect session id when a workout came from "Add as workout" (D-090). Prevents adding the same session twice; the Activity row shows "Added".
- Weight stays in `weight_entries` (Phase 1); the app accepts 30-300 kg, 1 decimal.
- Exercise sessions from Health Connect are not stored; read live for today's Activity card.
- Avatar (D-086): private bucket `avatars`, `image/jpeg`, 2 MB. Policies: select/update/delete where the first folder is the user's id; insert and update `with check` require `name = auth.uid() || '/avatar.jpg'` exactly (one file per user). `profiles.avatar_updated_at timestamptz` null = no photo. It is **not** in `Profile.toJson` (a profile-form save must not wipe it); only the avatar upload/remove calls write it. Remove = delete the object, then null the column. `delete-account`: `sweepPhotos(bucket)` runs for `meal-photos` and `avatars`, before and after `deleteUser`.


## Phase 6 (planned, egm-reviewed): `20261226000000_phase6_quests_badges.sql`
`user_id` -> auth.users on delete cascade, policies `to authenticated` with `(select auth.uid())`. Grants are explicit and start from nothing, because Supabase's default privileges give `authenticated` full rights on new tables and a column grant does not narrow a table grant (D-102): `revoke all on quests, badges from anon, authenticated;` then the grants below; `service_role` gets `select, insert` on both.

- `quests`: primary key `(user_id, week_start, slot)`; `week_start date` (Monday of the quest week in the profile time zone; check `extract(isodow from week_start) = 1`); `slot smallint` 1-3; `kind text` in `log, train, protein, water, sleep, calories, weight, cardio, steps`, `unique (user_id, week_start, kind)`; `target int` (1-7 for day kinds, 1-500 km for cardio, 1000-50000 steps); `last int` 0-100000 (last week's value, rounded half up); `why text` 1-120 chars; `reward text` `freeze` or `badge`; `source text` `ai` or `rules`; `completed_on date` null or between `week_start` and `week_start + 6`; `created_at timestamptz default now()`. Grants: `select`, `update (completed_on)` to `authenticated`. Policies: select own rows; update `using (user_id = (select auth.uid()) and completed_on is null) with check (user_id = (select auth.uid()) and completed_on is not null)`, so `completed_on` is written once and never moved or cleared. Users cannot insert or delete; only `weekly-quests` (service role) inserts. Titles are not stored; the app builds them from `kind` + `target`.
- `badges`: primary key `(user_id, badge)`; `badge text` checked against the 28 keys in CALCULATIONS.md; `earned_on date`; `created_at`. Grants `select, insert` to `authenticated`; policies select and insert own rows. No update or delete: a badge stays even if the logs behind it are deleted.
- Quota: `alter table public.ai_usage drop constraint ai_usage_kind_check, add constraint ai_usage_kind_check check (kind in ('meal','workout','summary','quests'));` (the constraint name is checked against `pg_constraint` before writing the migration).
- Both functions below: `language sql`, `stable`, `security invoker`, `set search_path = ''`, filter `user_id = (select auth.uid())` besides RLS, `revoke execute ... from public, anon`, `grant execute ... to authenticated`. The zone comes from `qf_user_zone()` (plpgsql, security invoker): the caller's profile zone, or UTC when it is missing or a name Postgres doesn't know, so a bad zone never fails the call. `day_totals` is plpgsql (range check); `log_days` is plain SQL.
- `log_days() returns date[]`: sorted distinct days with a meal (`eaten_at`), workout (`performed_at`), water (`logged_at`), weight (`measured_at`) or sleep night (`day` as stored). One array, not a set of rows, because PostgREST caps rows at 1000 (`max_rows`) and a long streak would be cut silently.
- `day_totals(p_from date, p_to date) returns table(day date, logged bool, meals int, kcal numeric, protein_g numeric, water_ml int, sleep_min int, weighed bool, trained bool, workouts int, cardio_km numeric, run_km numeric, steps int)`: one row per date, both ends inclusive (`generate_series`). Error if `p_to < p_from` or more than 400 days. Sums and counts are 0 when empty; `sleep_min` (`floor(extract(epoch from wake_at - bed_at) / 60)` of the night with that `day`) and `steps` (`activity_days.steps`) are null when none. Meal sums group items by their meal's local day. `workouts` counts workouts; `cardio_km` sums `workout_entries.distance_km` where `kind = 'cardio'`, `run_km` only those with `exercise_key = 'run'` (D-066), by the workout's local day. `logged` = a meal, workout, water entry, weight entry or sleep night that day; steps alone never make a day logged. Used by quests (5 weeks) and by Phase 7 Progress.
- PR and running stats are not computed in SQL: the app folds the existing D-066 Dart rules over the workout history (D-102), so there is one copy of those rules.

## Phase 7: `20261227000000_phase7_summaries.sql`
- `summaries`: primary key `(user_id, range, period_start)`; `range text` in `week, month, 3m, 6m, year`; `period_start date`; `input_hash text` (sha-256 of the aggregate sent to the AI); `insights jsonb` (array of 3 strings, each 1-140 chars, checked); `ai_provider`, `ai_model text`; `created_at`. Written only by `progress-summary` (service role). RLS enabled explicitly. Grants: `revoke all from anon, authenticated`, then `select` to `authenticated`, `select, insert, update` to `service_role`. Policy: select own rows. One row per range and period (D-017 "cached per user/range/period"); a newer summary of the same period replaces it.
- Progress reads `day_totals` (Phase 6 migration; `workouts` and `run_km` columns added for Progress before that migration was pushed).

## Phase 8b: `20261229000000_phase8b_pro.sql` (D-116, D-117)
- `entitlements(user_id, source 'play'|'grant', purchase_token unique, base_plan, expires_at, auto_renewing, note, checked_at)`, primary key `(user_id, source)`; a play row needs a token. RLS on; `authenticated` may select only `user_id, source, base_plan, expires_at, auto_renewing` of its own rows (column grant; token and note stay server-side); writes by `service_role`.
- `free_ai_usage(subject, day, kind, count)`: weekly free AI tries per HMAC of the Google account id (64 hex). No user id, no cascade: survives account deletion by design (privacy policy says so). Service role only.
- `take_free_quota(subject, kind, limit)` returns the tries left after this one, or -1 when none were left (sum of the last 7 UTC days under `pg_advisory_xact_lock`; D-118), `refund_free_quota` (gives one back from the newest used row of the last 2 UTC days, so a call across midnight UTC still refunds; migration 20261230000000): security definer, `search_path = ''`, execute revoked from `public, anon, authenticated`, granted to `service_role`.
- `grant_pro(email, days 1-3660, note)`: security invoker, execute revoked from `public, anon, authenticated`; for the SQL editor (SETUP.md 13). Needs a confirmed email; extends from the later of the current end and now.
