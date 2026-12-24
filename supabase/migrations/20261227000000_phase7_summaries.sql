-- Phase 7: cached AI progress summaries (D-017, D-104, D-105). Written only by progress-summary
-- (service role); the app only reads its own rows. Grants start from nothing (see Phase 6).

create table public.summaries (
  user_id      uuid not null references auth.users (id) on delete cascade,
  range        text not null check (range in ('week', 'month', '3m', '6m', 'year')),
  period_start date not null,
  input_hash   text not null check (input_hash ~ '^[0-9a-f]{64}$'), -- sha-256 of the AI user message
  insights     jsonb not null check (
    jsonb_typeof(insights) = 'array'
    and jsonb_array_length(insights) = 3
    and not jsonb_path_exists(insights, '$[*] ? (@.type() != "string")')
    and char_length(insights ->> 0) between 1 and 140
    and char_length(insights ->> 1) between 1 and 140
    and char_length(insights ->> 2) between 1 and 140),
  ai_provider  text not null check (ai_provider in ('openai', 'gemini')),
  ai_model     text not null check (char_length(ai_model) between 1 and 100),
  created_at   timestamptz not null default now(),
  primary key (user_id, range, period_start)
);

alter table public.summaries enable row level security;
revoke all on public.summaries from anon, authenticated;
grant select on public.summaries to authenticated;
grant select, insert, update on public.summaries to service_role;

create policy "summaries: read own" on public.summaries for select to authenticated
  using (user_id = (select auth.uid()));
