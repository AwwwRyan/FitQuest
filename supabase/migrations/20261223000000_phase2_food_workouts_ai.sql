-- Phase 2: food and workout tables, AI quota, private meal-photo storage.
-- Every table has RLS; a user can only touch rows where the owner column = auth.uid().
-- Child rows carry user_id too and a composite FK to the parent, so a user can never
-- attach rows to someone else's meal or workout.
-- Later phases (water, sleep, quests, badges, summaries) add their own migrations.

-- ---------------------------------------------------------------- meals
create table public.meals (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references auth.users (id) on delete cascade,
  eaten_at   timestamptz not null default now(),
  note       text check (char_length(note) <= 500),
  -- Private bucket path, exactly {user_id}/{meal_id}.jpg (D-012).
  photo_path text,
  -- What the AI said, kept per meal (D-012). Written by the app from the function's reply.
  ai_provider text check (char_length(ai_provider) <= 40),
  ai_model    text check (char_length(ai_model) <= 80),
  ai_raw      jsonb check (pg_column_size(ai_raw) <= 20000),
  created_at timestamptz not null default now(),
  unique (id, user_id),
  check (photo_path is null or photo_path = user_id::text || '/' || id::text || '.jpg')
);
create index meals_user_eaten_idx on public.meals (user_id, eaten_at desc);

create table public.meal_items (
  id                   uuid primary key default gen_random_uuid(),
  meal_id              uuid not null,
  user_id              uuid not null,
  position             int not null default 0,
  name                 text not null check (char_length(name) between 1 and 120),
  quantity_description text check (char_length(quantity_description) <= 120),
  grams                numeric(7, 1) not null check (grams between 0 and 5000),
  kcal                 numeric(7, 1) not null check (kcal between 0 and 5000),
  protein_g            numeric(6, 1) not null check (protein_g between 0 and 500),
  carbs_g              numeric(6, 1) not null check (carbs_g between 0 and 1000),
  fat_g                numeric(6, 1) not null check (fat_g between 0 and 500),
  fiber_g              numeric(6, 1) not null default 0 check (fiber_g between 0 and 200),
  confidence           text check (confidence in ('low', 'medium', 'high')),
  -- true once the user changed a value by hand (stops proportional rescaling, D-012).
  edited               boolean not null default false,
  foreign key (meal_id, user_id) references public.meals (id, user_id) on delete cascade
);
create index meal_items_meal_idx on public.meal_items (meal_id);

-- ------------------------------------------------------------- workouts
create table public.workouts (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references auth.users (id) on delete cascade,
  performed_at timestamptz not null default now(),
  title        text check (char_length(title) <= 80),
  raw_text     text check (char_length(raw_text) <= 2000),
  ai_provider  text check (char_length(ai_provider) <= 40),
  ai_model     text check (char_length(ai_model) <= 80),
  created_at   timestamptz not null default now(),
  unique (id, user_id)
);
create index workouts_user_performed_idx on public.workouts (user_id, performed_at desc);

-- One row per strength set or cardio effort, so PRs are a plain query (D-013).
create table public.workout_entries (
  id           uuid primary key default gen_random_uuid(),
  workout_id   uuid not null,
  user_id      uuid not null,
  position     int not null default 0,
  kind         text not null check (kind in ('strength', 'cardio')),
  exercise     text not null check (char_length(exercise) between 1 and 80),
  -- Grouping key for PRs; the normalisation rule is still open (Q-010).
  exercise_key text generated always as (lower(btrim(exercise))) stored,
  reps         int check (reps between 1 and 1000),
  weight_kg    numeric(6, 1) check (weight_kg between 0 and 1000),
  distance_km  numeric(7, 2) check (distance_km between 0 and 1000),
  duration_s   int check (duration_s between 1 and 172800),
  foreign key (workout_id, user_id) references public.workouts (id, user_id) on delete cascade,
  check (
    (kind = 'strength' and reps is not null and weight_kg is not null)
    or (kind = 'cardio' and (distance_km is not null or duration_s is not null))
  )
);
create index workout_entries_workout_idx on public.workout_entries (workout_id);
create index workout_entries_user_key_idx on public.workout_entries (user_id, exercise_key);

-- ------------------------------------------------------------------ RLS
alter table public.meals           enable row level security;
alter table public.meal_items      enable row level security;
alter table public.workouts        enable row level security;
alter table public.workout_entries enable row level security;

-- Explicit grants, so the tables work whether or not the project auto-exposes new tables.
revoke all on public.meals, public.meal_items, public.workouts, public.workout_entries from anon;
grant select, insert, update, delete
  on public.meals, public.meal_items, public.workouts, public.workout_entries to authenticated;

do $$
declare t text;
begin
  foreach t in array array['meals', 'meal_items', 'workouts', 'workout_entries'] loop
    execute format('create policy %I on public.%I for select to authenticated using (user_id = (select auth.uid()))', t || ': read own', t);
    execute format('create policy %I on public.%I for insert to authenticated with check (user_id = (select auth.uid()))', t || ': insert own', t);
    execute format('create policy %I on public.%I for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()))', t || ': update own', t);
    execute format('create policy %I on public.%I for delete to authenticated using (user_id = (select auth.uid()))', t || ': delete own', t);
  end loop;
end $$;

-- ------------------------------------------------------------ AI quota
-- Counted per user per local day (profiles.timezone) and kind. Only the Edge Functions
-- (service role) can touch it: RLS is on and there are no policies for app users.
create table public.ai_usage (
  user_id uuid not null references auth.users (id) on delete cascade,
  day     date not null,
  kind    text not null check (kind in ('meal', 'workout', 'summary')),
  count   int  not null default 0,
  primary key (user_id, day, kind)
);
alter table public.ai_usage enable row level security;
revoke all on public.ai_usage from anon, authenticated; -- belt and braces on top of RLS

-- Atomically takes one unit. Returns false when the daily limit is already used.
create function public.take_ai_quota(p_user uuid, p_kind text, p_limit int)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_day date;
  v_count int;
begin
  begin
    select (now() at time zone coalesce(
             (select p.timezone from public.profiles p where p.id = p_user), 'UTC'))::date
      into v_day;
  exception when others then -- unknown zone name in the profile
    v_day := (now() at time zone 'UTC')::date;
  end;
  insert into public.ai_usage as u (user_id, day, kind, count)
  values (p_user, v_day, p_kind, 1)
  on conflict (user_id, day, kind)
    do update set count = u.count + 1 where u.count < p_limit
  returning u.count into v_count;
  return v_count is not null;
end;
$$;
revoke all on function public.take_ai_quota(uuid, text, int) from public, anon, authenticated;
grant execute on function public.take_ai_quota(uuid, text, int) to service_role;

-- Gives a unit back when the AI provider failed or found nothing (not the user's doing).
create function public.refund_ai_quota(p_user uuid, p_kind text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_day date;
begin
  begin
    select (now() at time zone coalesce(
             (select p.timezone from public.profiles p where p.id = p_user), 'UTC'))::date
      into v_day;
  exception when others then
    v_day := (now() at time zone 'UTC')::date;
  end;
  update public.ai_usage set count = greatest(count - 1, 0)
   where user_id = p_user and day = v_day and kind = p_kind;
end;
$$;
revoke all on function public.refund_ai_quota(uuid, text) from public, anon, authenticated;
grant execute on function public.refund_ai_quota(uuid, text) to service_role;

-- -------------------------------------------------------------- storage
-- Private bucket, JPEG only, 5 MB. Each user only reaches their own folder.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('meal-photos', 'meal-photos', false, 5242880, array['image/jpeg']);

create policy "meal photos: read own" on storage.objects
  for select to authenticated
  using (bucket_id = 'meal-photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
-- Names must look like {user_id}/{uuid}.jpg so a user can't stash arbitrary files.
create policy "meal photos: insert own" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'meal-photos' and (storage.foldername(name))[1] = (select auth.uid())::text
    and name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.jpg$');
create policy "meal photos: update own" on storage.objects
  for update to authenticated
  using (bucket_id = 'meal-photos' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'meal-photos' and (storage.foldername(name))[1] = (select auth.uid())::text
    and name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.jpg$');
create policy "meal photos: delete own" on storage.objects
  for delete to authenticated
  using (bucket_id = 'meal-photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
