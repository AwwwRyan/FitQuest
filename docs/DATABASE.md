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
`workouts`: `performed_at`, `title`, `raw_text` (2000), `ai_provider`, `ai_model`. `workout_entries`: one row per strength set or cardio effort: `kind`, `exercise`, generated `exercise_key = lower(btrim(exercise))` (PR grouping; final rule is Q-010), `reps`, `weight_kg`, `distance_km`, `duration_s`. A check enforces strength = reps and weight, cardio = distance or duration.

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

