-- Phase 6: weekly quests, badges, and read-only day helpers (D-100..D-103).
-- Grants start from nothing: Supabase's default privileges would give `authenticated` every
-- right on a new table, and a column grant does not narrow a table grant (D-102).

-- ------------------------------------------------------------ quests: written only by weekly-quests
create table public.quests (
  user_id      uuid not null references auth.users (id) on delete cascade,
  week_start   date not null check (extract(isodow from week_start) = 1), -- Monday, profile time zone
  slot         smallint not null check (slot between 1 and 3),
  kind         text not null check (kind in ('log', 'train', 'protein', 'water', 'sleep', 'calories', 'weight', 'cardio', 'steps')),
  target       int not null,
  last         int not null check (last between 0 and 100000),
  why          text not null check (char_length(why) between 1 and 120),
  reward       text not null check (reward in ('freeze', 'badge')),
  source       text not null check (source in ('ai', 'rules')),
  completed_on date check (completed_on between week_start and week_start + 6),
  created_at   timestamptz not null default now(),
  primary key (user_id, week_start, slot),
  unique (user_id, week_start, kind),
  check (case kind
           when 'cardio' then target between 1 and 500
           when 'steps' then target between 1000 and 50000
           else target between 1 and 7 end)
);

-- ------------------------------------------------------------ badges: sticky, never updated or deleted
create table public.badges (
  user_id    uuid not null references auth.users (id) on delete cascade,
  badge      text not null check (badge in (
    'first_log', 'streak_7', 'streak_30', 'streak_100',
    'first_workout', 'workouts_10', 'workouts_50', 'workouts_100',
    'first_pr', 'prs_10', 'bw_bench',
    'first_5k', 'first_10k', 'run_100',
    'protein_week', 'water_week', 'sleep_week',
    'first_quest', 'perfect_week',
    'q_log', 'q_train', 'q_protein', 'q_water', 'q_sleep', 'q_calories', 'q_weight', 'q_cardio', 'q_steps')),
  earned_on  date not null,
  created_at timestamptz not null default now(),
  primary key (user_id, badge)
);

alter table public.quests enable row level security;
alter table public.badges enable row level security;
revoke all on public.quests, public.badges from anon, authenticated;
grant select, update (completed_on) on public.quests to authenticated;
grant select, insert on public.badges to authenticated;
grant select, insert on public.quests, public.badges to service_role;

create policy "quests: read own" on public.quests for select to authenticated
  using (user_id = (select auth.uid()));
-- completed_on is written once: only while null, only to a date (the table check bounds it).
create policy "quests: complete own once" on public.quests for update to authenticated
  using (user_id = (select auth.uid()) and completed_on is null)
  with check (user_id = (select auth.uid()) and completed_on is not null);
create policy "badges: read own" on public.badges for select to authenticated
  using (user_id = (select auth.uid()));
create policy "badges: insert own" on public.badges for insert to authenticated
  with check (user_id = (select auth.uid()));

-- ------------------------------------------------------------ quota kind for weekly-quests
alter table public.ai_usage
  drop constraint ai_usage_kind_check,
  add constraint ai_usage_kind_check check (kind in ('meal', 'workout', 'summary', 'quests'));

-- ------------------------------------------------------------ the caller's time zone, UTC if unknown
create function public.qf_user_zone()
returns text
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  z text;
begin
  select p.timezone into z from public.profiles p where p.id = (select auth.uid());
  perform now() at time zone coalesce(z, 'UTC'); -- raises on a name Postgres doesn't know
  return coalesce(z, 'UTC');
exception when others then
  return 'UTC';
end;
$$;
revoke all on function public.qf_user_zone() from public, anon;
grant execute on function public.qf_user_zone() to authenticated;

-- ------------------------------------------------------------ every day with a log (streaks)
-- One array, not a set of rows: PostgREST caps rows at 1000 and a long streak would be cut.
create function public.log_days()
returns date[]
language sql
stable
security invoker
set search_path = ''
as $$
  with z as (select public.qf_user_zone() as tz), me as (select (select auth.uid()) as id)
  select coalesce(array_agg(d order by d), '{}') from (
    select (m.eaten_at at time zone z.tz)::date as d from public.meals m, z, me where m.user_id = me.id
    union select (w.performed_at at time zone z.tz)::date from public.workouts w, z, me where w.user_id = me.id
    union select (x.logged_at at time zone z.tz)::date from public.water_entries x, z, me where x.user_id = me.id
    union select (e.measured_at at time zone z.tz)::date from public.weight_entries e, z, me where e.user_id = me.id
    union select s.day from public.sleep_entries s, me where s.user_id = me.id
  ) days;
$$;
revoke all on function public.log_days() from public, anon;
grant execute on function public.log_days() to authenticated;

-- ------------------------------------------------------------ per-day totals (quests, Phase 7)
create function public.day_totals(p_from date, p_to date)
returns table (
  day date, logged boolean, meals int, kcal numeric, protein_g numeric, water_ml int,
  sleep_min int, weighed boolean, trained boolean, workouts int, cardio_km numeric, run_km numeric, steps int
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  tz text := public.qf_user_zone();
  me uuid := (select auth.uid());
begin
  if p_to < p_from or p_to - p_from >= 400 then
    raise exception 'day_totals: range must be 1-400 days';
  end if;
  return query
  with days as (select g::date as d from generate_series(p_from, p_to, interval '1 day') g),
  m as (
    select (ml.eaten_at at time zone tz)::date as d, count(distinct ml.id)::int as n,
           coalesce(sum(i.kcal), 0) as kcal, coalesce(sum(i.protein_g), 0) as protein
    from public.meals ml left join public.meal_items i on i.meal_id = ml.id and i.user_id = me
    where ml.user_id = me and (ml.eaten_at at time zone tz)::date between p_from and p_to
    group by 1),
  wa as (
    select (x.logged_at at time zone tz)::date as d, sum(x.ml)::int as ml
    from public.water_entries x
    where x.user_id = me and (x.logged_at at time zone tz)::date between p_from and p_to
    group by 1),
  sl as (
    select s.day as d, floor(extract(epoch from s.wake_at - s.bed_at) / 60)::int as mins
    from public.sleep_entries s where s.user_id = me and s.day between p_from and p_to),
  we as (
    select distinct (e.measured_at at time zone tz)::date as d
    from public.weight_entries e
    where e.user_id = me and (e.measured_at at time zone tz)::date between p_from and p_to),
  wo as (
    select (w.performed_at at time zone tz)::date as d, count(distinct w.id)::int as n,
           coalesce(sum(en.distance_km) filter (where en.kind = 'cardio'), 0) as km,
           coalesce(sum(en.distance_km) filter (where en.kind = 'cardio' and en.exercise_key = 'run'), 0) as run
    from public.workouts w left join public.workout_entries en on en.workout_id = w.id and en.user_id = me
    where w.user_id = me and (w.performed_at at time zone tz)::date between p_from and p_to
    group by 1),
  ac as (
    select a.day as d, a.steps from public.activity_days a
    where a.user_id = me and a.day between p_from and p_to)
  select days.d,
         (m.d is not null or wa.d is not null or sl.d is not null or we.d is not null or wo.d is not null),
         coalesce(m.n, 0), coalesce(m.kcal, 0), coalesce(m.protein, 0), coalesce(wa.ml, 0),
         sl.mins, we.d is not null, wo.d is not null, coalesce(wo.n, 0), coalesce(wo.km, 0), coalesce(wo.run, 0), ac.steps
  from days
  left join m on m.d = days.d left join wa on wa.d = days.d left join sl on sl.d = days.d
  left join we on we.d = days.d left join wo on wo.d = days.d left join ac on ac.d = days.d
  order by days.d;
end;
$$;
revoke all on function public.day_totals(date, date) from public, anon;
grant execute on function public.day_totals(date, date) to authenticated;
