-- Phase 5: water, sleep, Health Connect daily activity, avatar photo (D-086..D-091).
-- Same pattern as earlier tables: owner-only RLS, anon has no access.

-- ------------------------------------------------------------ water (D-087)
create table public.water_entries (
  id        uuid primary key default gen_random_uuid(),
  user_id   uuid not null references auth.users (id) on delete cascade,
  ml        int not null check (ml between 1 and 5000),
  logged_at timestamptz not null default now()
);
create index water_entries_user_logged_idx on public.water_entries (user_id, logged_at desc);

-- ------------------------------------------------------------ sleep (D-088): one night per wake-up day
create table public.sleep_entries (
  user_id uuid not null references auth.users (id) on delete cascade,
  day     date not null, -- wake-up date in the profile time zone
  bed_at  timestamptz not null,
  wake_at timestamptz not null,
  rested  smallint check (rested between 1 and 5),
  primary key (user_id, day),
  check (wake_at > bed_at and wake_at - bed_at <= interval '16 hours')
);

-- ------------------------------------------------------------ Health Connect daily totals (D-015, D-091)
-- Written only by the app's sync; never read by target or calorie code.
create table public.activity_days (
  user_id     uuid not null references auth.users (id) on delete cascade,
  day         date not null, -- profile time zone
  steps       int check (steps between 0 and 200000),
  active_kcal int check (active_kcal between 0 and 20000),
  primary key (user_id, day)
);

-- ------------------------------------------------------------ "Add as workout" (D-090): one workout per Health Connect session
alter table public.workouts
  add column source_id text check (char_length(source_id) between 1 and 200),
  add constraint workouts_user_source_key unique (user_id, source_id);

-- ------------------------------------------------------------ RLS
alter table public.water_entries enable row level security;
alter table public.sleep_entries enable row level security;
alter table public.activity_days enable row level security;
revoke all on public.water_entries, public.sleep_entries, public.activity_days from anon;
grant select, insert, update, delete on public.water_entries, public.sleep_entries, public.activity_days to authenticated;

create policy "water_entries: read own" on public.water_entries for select to authenticated using (user_id = (select auth.uid()));
create policy "water_entries: insert own" on public.water_entries for insert to authenticated with check (user_id = (select auth.uid()));
create policy "water_entries: update own" on public.water_entries for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "water_entries: delete own" on public.water_entries for delete to authenticated using (user_id = (select auth.uid()));

create policy "sleep_entries: read own" on public.sleep_entries for select to authenticated using (user_id = (select auth.uid()));
create policy "sleep_entries: insert own" on public.sleep_entries for insert to authenticated with check (user_id = (select auth.uid()));
create policy "sleep_entries: update own" on public.sleep_entries for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "sleep_entries: delete own" on public.sleep_entries for delete to authenticated using (user_id = (select auth.uid()));

create policy "activity_days: read own" on public.activity_days for select to authenticated using (user_id = (select auth.uid()));
create policy "activity_days: insert own" on public.activity_days for insert to authenticated with check (user_id = (select auth.uid()));
create policy "activity_days: update own" on public.activity_days for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "activity_days: delete own" on public.activity_days for delete to authenticated using (user_id = (select auth.uid()));

-- ------------------------------------------------------------ avatar (D-086)
-- null = no photo (the first initial shows). Written only by the avatar upload/remove calls.
alter table public.profiles add column avatar_updated_at timestamptz;

-- Private bucket, JPEG only, 2 MB, exactly one file per user: {user_id}/avatar.jpg.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', false, 2097152, array['image/jpeg']);

create policy "avatars: read own" on storage.objects
  for select to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "avatars: insert own" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'avatars' and name = (select auth.uid())::text || '/avatar.jpg');
create policy "avatars: update own" on storage.objects
  for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'avatars' and name = (select auth.uid())::text || '/avatar.jpg');
create policy "avatars: delete own" on storage.objects
  for delete to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
