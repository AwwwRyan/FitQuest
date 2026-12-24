-- Removes what supabase/dev/seed_dummy.sql added (dev only). Paste into the Supabase SQL editor and run.
-- Badges are sticky, so badges earned since the seed ran are removed too; the app re-awards any that
-- your real logs still earn on its next load. Summaries written from dummy data are removed as well.
do $$
declare
  uid uuid := (select id from auth.users where email = 'YOUR_EMAIL_HERE');
  seeded_at timestamptz;
begin
  if uid is null then raise exception 'No user with that email'; end if;
  seeded_at := (select min(created_at) from public.workouts where user_id = uid and raw_text = 'seed:dummy');
  delete from public.workouts where user_id = uid and raw_text = 'seed:dummy';   -- entries cascade
  delete from public.meals where user_id = uid and note = 'seed:dummy';          -- items cascade
  delete from public.water_entries where user_id = uid and extract(microseconds from logged_at)::int % 1000000 = 424242;
  delete from public.weight_entries where user_id = uid and extract(microseconds from measured_at)::int % 1000000 = 424242;
  delete from public.sleep_entries where user_id = uid and extract(microseconds from bed_at)::int % 1000000 = 424242;
  if seeded_at is not null then
    delete from public.badges where user_id = uid and created_at >= seeded_at;
    delete from public.summaries where user_id = uid and created_at >= seeded_at;
  end if;
end $$;
