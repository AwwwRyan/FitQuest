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
