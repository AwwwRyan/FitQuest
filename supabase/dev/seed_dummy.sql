-- Dummy history for testing Progress (dev only). Paste into the Supabase SQL editor and run.
-- Put your account's email on the next line. Days: 15 Nov 2025 .. 18 Dec 2026, in your profile time zone.
-- Every row is marked (raw_text/note 'seed:dummy', or a .424242 s timestamp fraction) so
-- supabase/dev/clear_dummy.sql removes exactly these rows. Days that already have a sleep entry are skipped.
do $$
declare
  uid uuid := (select id from auth.users where email = 'YOUR_EMAIL_HERE');
  tz text;
  d date;
  n int := 0;          -- day index, drives the slow trends
  w uuid;
  m uuid;
  ts timestamptz;
  km numeric;
  lift record;
begin
  if uid is null then raise exception 'No user with that email'; end if;
  tz := (select timezone from public.profiles where id = uid);
  perform setseed(0.42);

  for d in select generate_series(date '2025-11-15', date '2026-12-18', interval '1 day')::date loop
    n := n + 1;

    -- Workouts: Mon/Wed/Fri lifting most weeks, a Saturday run, the odd missed week.
    if extract(week from d)::int % 9 <> 0 then
      if extract(isodow from d) in (1, 3, 5) and random() < 0.85 then
        ts := (d + time '18:30') at time zone tz;
        insert into public.workouts (user_id, performed_at, title, raw_text)
          values (uid, ts, case extract(isodow from d) when 1 then 'Legs' when 3 then 'Push' else 'Pull' end, 'seed:dummy')
          returning id into w;
        for lift in
          select * from (values
            (1, 'squat', 60 + n * 0.08), (1, 'romanian deadlift', 50 + n * 0.06), (1, 'calf raise', 20 + n * 0.04),
            (3, 'bench press', 45 + n * 0.05), (3, 'overhead press', 30 + n * 0.03), (3, 'tricep pushdown', 15 + n * 0.02),
            (5, 'deadlift', 70 + n * 0.09), (5, 'barbell row', 40 + n * 0.05), (5, 'bicep curl', 10 + n * 0.015)
          ) as t(dow, exercise, top)
          where t.dow = extract(isodow from d)
        loop
          for s in 0..2 loop
            insert into public.workout_entries (workout_id, user_id, position, kind, exercise, reps, weight_kg)
              values (w, uid, s, 'strength', lift.exercise, 8 + (random() * 4)::int,
                      round(least(lift.top, 140) / 2.5) * 2.5 - case when s = 0 then 5 else 0 end);
          end loop;
        end loop;
      end if;
      if extract(isodow from d) = 6 and random() < 0.75 then
        km := round((3 + random() * 4)::numeric, 1);
        insert into public.workouts (user_id, performed_at, title, raw_text)
          values (uid, (d + time '08:00') at time zone tz, 'Run', 'seed:dummy') returning id into w;
        insert into public.workout_entries (workout_id, user_id, position, kind, exercise, distance_km, duration_s)
          values (w, uid, 0, 'cardio', 'run', km, (km * (330 + random() * 60))::int);
      end if;
    end if;

    -- Food: most days, 3-4 meals of 380-560 kcal, about 30-45 g protein each.
    if random() < 0.88 then
      for k in 0..(2 + (random() < 0.4)::int) loop
        insert into public.meals (user_id, eaten_at, note)
          values (uid, (d + time '08:00' + k * interval '4 hours') at time zone tz, 'seed:dummy') returning id into m;
        insert into public.meal_items (meal_id, user_id, name, grams, kcal, protein_g, carbs_g, fat_g)
          values (m, uid, (array['Oats and whey', 'Chicken rice bowl', 'Paneer wrap', 'Dal and roti', 'Greek yogurt'])[1 + (random() * 4)::int],
                  300, round((380 + random() * 180)::numeric), round((28 + random() * 18)::numeric), 70, 18);
      end loop;
    end if;

    -- Water: 4-10 glasses of 250 ml.
    if random() < 0.85 then
      insert into public.water_entries (user_id, ml, logged_at)
        select uid, 250, (d + time '09:00' + g * interval '75 minutes' + interval '0.424242 seconds') at time zone tz
        from generate_series(1, 4 + (random() * 6)::int) g;
    end if;

    -- Sleep: 6-8.5 h most nights, woke on this day.
    if random() < 0.8 then
      ts := (d + time '07:00') at time zone tz;
      insert into public.sleep_entries (user_id, day, bed_at, wake_at, rested)
        values (uid, d, ts - make_interval(mins => (360 + random() * 150)::int) + interval '0.424242 seconds', ts, 2 + (random() * 3)::int)
        on conflict do nothing;
    end if;

    -- Weight: 2-3 times a week, 84.5 kg drifting down to about 81 with day-to-day noise.
    if extract(isodow from d) in (1, 4, 7) and random() < 0.8 then
      insert into public.weight_entries (user_id, weight_kg, measured_at)
        values (uid, round((84.5 - n * 0.009 + (random() - 0.5) * 0.8)::numeric, 1),
                (d + time '07:15' + interval '0.424242 seconds') at time zone tz);
    end if;
  end loop;
end $$;
