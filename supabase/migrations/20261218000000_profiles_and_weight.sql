-- Phase 1: profile and weight history. Phase 2 reviews and extends (D-038).
-- Every table has RLS; a user can only touch rows where the owner column = auth.uid().

create table public.profiles (
  id            uuid primary key references auth.users (id) on delete cascade,
  display_name  text not null check (char_length(display_name) between 1 and 60),
  sex           text not null check (sex in ('male', 'female')),
  date_of_birth date not null check (date_of_birth <= current_date),
  height_cm     numeric(5, 1) not null check (height_cm between 100 and 250),
  activity_level text not null
    check (activity_level in ('sedentary', 'light', 'moderate', 'active', 'very_active')),
  goal          text not null check (goal in ('lose', 'maintain', 'gain')),
  -- IANA name, e.g. Asia/Kolkata (D-006). Validated in the app against the tz database.
  timezone      text not null check (char_length(timezone) between 1 and 64),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

alter table public.profiles enable row level security;

create policy "profiles: read own" on public.profiles
  for select to authenticated using (id = (select auth.uid()));
create policy "profiles: insert own" on public.profiles
  for insert to authenticated with check (id = (select auth.uid()));
create policy "profiles: update own" on public.profiles
  for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));
-- No delete policy: account deletion removes the auth user, which cascades (Phase 8).

-- Any number of entries, any time (D-027). No uniqueness per day.
create table public.weight_entries (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references auth.users (id) on delete cascade,
  weight_kg   numeric(5, 1) not null check (weight_kg between 30 and 300),
  measured_at timestamptz not null default now(),
  created_at  timestamptz not null default now()
);

create index weight_entries_user_measured_idx
  on public.weight_entries (user_id, measured_at desc, created_at desc);

alter table public.weight_entries enable row level security;

create policy "weight: read own" on public.weight_entries
  for select to authenticated using (user_id = (select auth.uid()));
create policy "weight: insert own" on public.weight_entries
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "weight: update own" on public.weight_entries
  for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "weight: delete own" on public.weight_entries
  for delete to authenticated using (user_id = (select auth.uid()));
