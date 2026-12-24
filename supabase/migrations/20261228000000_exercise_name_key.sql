-- D-109: exercise names that differ only by plural ("calf raises" / "calf raise") are one exercise.
-- The app now saves names through exerciseKey() (lib/features/workout/domain/workout.dart); this rewrites
-- rows saved before it with the same rule, so exercise_key (lower+btrim) matches for PR checks and
-- day_totals' run km. One-off: the helper lives in pg_temp and is gone after this session.
-- Rule (keep in step with exerciseKey and test/workout/exercise_key_test.dart): lowercase, trim, single
-- spaces; the last word stays when it is "abs" or "pilates" or ends in ics/ss/is/us; else ies -> y (4+
-- letters), (ch|sh|x|ss)es -> drop es, s -> drop s (3+ letters).

create function pg_temp.qf_exercise_key(t text) returns text language sql immutable as $$
  select case
    when w in ('abs', 'pilates') or w ~ '(ics|ss|is|us)$' then s
    when length(w) >= 4 and w ~ 'ies$' then regexp_replace(s, 'ies$', 'y')
    when w ~ '(ch|sh|x|ss)es$' then regexp_replace(s, 'es$', '')
    when length(w) >= 3 and w ~ 's$' then regexp_replace(s, 's$', '')
    else s
  end
  from (select s, substring(s from '([^ ]+)$') as w
        from (select regexp_replace(lower(btrim(t)), '\s+', ' ', 'g') as s) a) b
$$;

update public.workout_entries
   set exercise = pg_temp.qf_exercise_key(exercise)
 where exercise is distinct from pg_temp.qf_exercise_key(exercise);

-- Plan days: same rule, first occurrence kept when two entries merge.
update public.plan_days p
   set exercises = (
     select array_agg(k order by first_at)
       from (select pg_temp.qf_exercise_key(x) as k, min(i) as first_at
               from unnest(p.exercises) with ordinality as u(x, i)
              group by 1) d
   )
 where exists (select 1 from unnest(p.exercises) x where x is distinct from pg_temp.qf_exercise_key(x));
