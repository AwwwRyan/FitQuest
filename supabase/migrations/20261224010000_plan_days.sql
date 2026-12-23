-- Phase 4b: the user's weekly plan (D-070). One row per planned weekday (ISO 1 = Monday, in the
-- profile time zone); a missing weekday is a rest day. Exercise names only; sets come from
-- the user's last session of that exercise.

-- True when every name is 1..80 characters after trimming, with 1..15 names and no nulls.
-- Written so that it never returns null: a null check result would let the row through.
create or replace function public.qf_names_ok(names text[])
returns boolean
language sql
immutable
set search_path = ''
as $$
  select names is not null
     and coalesce(array_ndims(names), 0) = 1
     and coalesce(cardinality(names), 0) between 1 and 15
     and array_position(names, null) is null
     and not exists (
       select 1 from unnest(names) as n where char_length(btrim(n)) not between 1 and 80
     );
$$;

create table public.plan_days (
  user_id    uuid not null references auth.users (id) on delete cascade,
  weekday    smallint not null check (weekday between 1 and 7),
  title      text not null check (char_length(btrim(title)) between 1 and 40),
  exercises  text[] not null check (public.qf_names_ok(exercises)),
  updated_at timestamptz not null default now(),
  primary key (user_id, weekday)
);

alter table public.plan_days enable row level security;
revoke all on public.plan_days from anon;
grant select, insert, update, delete on public.plan_days to authenticated;

create policy "plan_days: read own" on public.plan_days for select to authenticated using (user_id = (select auth.uid()));
create policy "plan_days: insert own" on public.plan_days for insert to authenticated with check (user_id = (select auth.uid()));
create policy "plan_days: update own" on public.plan_days for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "plan_days: delete own" on public.plan_days for delete to authenticated using (user_id = (select auth.uid()));
