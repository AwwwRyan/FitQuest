-- Phase 4: saved workout templates (D-013, D-066). A template is a title plus the text that is
-- sent to parse-workout, so it needs no new AI path.
create table public.workout_templates (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references auth.users (id) on delete cascade,
  title      text not null check (char_length(btrim(title)) between 1 and 60),
  raw_text   text not null check (char_length(btrim(raw_text)) between 1 and 2000),
  created_at timestamptz not null default now()
);
create index workout_templates_user_idx on public.workout_templates (user_id, created_at desc);

alter table public.workout_templates enable row level security;
revoke all on public.workout_templates from anon;
grant select, insert, update, delete on public.workout_templates to authenticated;

create policy "workout_templates: read own" on public.workout_templates for select to authenticated using (user_id = (select auth.uid()));
create policy "workout_templates: insert own" on public.workout_templates for insert to authenticated with check (user_id = (select auth.uid()));
create policy "workout_templates: update own" on public.workout_templates for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "workout_templates: delete own" on public.workout_templates for delete to authenticated using (user_id = (select auth.uid()));
