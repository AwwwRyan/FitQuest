-- Phase 8b: QuestFit Pro (D-116, D-117). Entitlements from Google Play or a developer grant,
-- weekly free AI tries that survive account deletion, and the grant helper for the SQL editor.

-- One row per user and source: a Play upgrade or a new grant overwrites its row.
create table public.entitlements (
  user_id        uuid not null references auth.users (id) on delete cascade,
  source         text not null check (source in ('play', 'grant')),
  purchase_token text unique,
  base_plan      text,
  expires_at     timestamptz not null,
  auto_renewing  boolean not null default false,
  note           text,
  checked_at     timestamptz not null default now(), -- last time Google confirmed a play row
  primary key (user_id, source),
  check (source <> 'play' or purchase_token is not null)
);
alter table public.entitlements enable row level security;
revoke all on public.entitlements from public, anon, authenticated;
-- The app reads its own status; the token and the grant note stay server-side.
grant select (user_id, source, base_plan, expires_at, auto_renewing) on public.entitlements to authenticated;
create policy entitlements_own_read on public.entitlements
  for select to authenticated using (user_id = (select auth.uid()));
grant select, insert, update, delete on public.entitlements to service_role;

-- Free tries are keyed by an HMAC of the Google account id (computed in the Edge Functions with a
-- secret), not by user id, so deleting the account and signing up again doesn't reset them (D-117).
-- No name, email or user id is stored here.
create table public.free_ai_usage (
  subject text not null check (length(subject) = 64),
  day     date not null,
  kind    text not null check (kind in ('meal', 'workout', 'summary', 'quests')),
  count   int  not null default 0,
  primary key (subject, day, kind)
);
alter table public.free_ai_usage enable row level security;
revoke all on public.free_ai_usage from public, anon, authenticated;
grant select, insert, update, delete on public.free_ai_usage to service_role;

-- Takes one free try when fewer than p_limit were used in the last 7 UTC days and returns the tries
-- left after it (shown to the user, D-118), or -1 when none were left.
-- The advisory lock makes count-then-insert atomic across parallel calls.
create function public.take_free_quota(p_subject text, p_kind text, p_limit int)
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_day  date := (now() at time zone 'UTC')::date;
  v_used int;
begin
  if p_limit <= 0 then
    return -1;
  end if;
  perform pg_advisory_xact_lock(hashtext('free:' || p_subject || ':' || p_kind));
  select coalesce(sum(count), 0) into v_used
    from public.free_ai_usage
   where subject = p_subject and kind = p_kind and day > v_day - 7;
  if v_used >= p_limit then
    return -1;
  end if;
  insert into public.free_ai_usage as u (subject, day, kind, count)
  values (p_subject, v_day, p_kind, 1)
  on conflict (subject, day, kind) do update set count = u.count + 1;
  return p_limit - v_used - 1;
end;
$$;

create function public.refund_free_quota(p_subject text, p_kind text)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.free_ai_usage set count = greatest(count - 1, 0)
   where subject = p_subject and kind = p_kind and day = (now() at time zone 'UTC')::date;
$$;

-- Postgres lets PUBLIC execute new functions: close them, then open them to the Edge Functions only.
revoke execute on function public.take_free_quota(text, text, int) from public, anon, authenticated;
revoke execute on function public.refund_free_quota(text, text) from public, anon, authenticated;
grant execute on function public.take_free_quota(text, text, int) to service_role;
grant execute on function public.refund_free_quota(text, text) to service_role;

-- Developer grant, run in the Supabase SQL editor (SETUP.md):
--   select public.grant_pro('friend@example.com', 30, 'tester');
-- Extends an existing grant from its end date (or from now). Security invoker: only a role that can
-- already read auth.users and write entitlements (the SQL editor's owner, the service role) can use it.
create function public.grant_pro(p_email text, p_days int, p_note text)
returns timestamptz
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_user uuid;
  v_exp  timestamptz;
begin
  if p_days is null or p_days < 1 or p_days > 3660 then
    raise exception 'days must be between 1 and 3660';
  end if;
  select id into v_user from auth.users
   where lower(email) = lower(btrim(p_email)) and email_confirmed_at is not null;
  if v_user is null then
    raise exception 'no confirmed account with that email';
  end if;
  insert into public.entitlements as e (user_id, source, expires_at, note, checked_at)
  values (v_user, 'grant', now() + make_interval(days => p_days), p_note, now())
  on conflict (user_id, source) do update
    set expires_at = greatest(e.expires_at, now()) + make_interval(days => p_days),
        note = excluded.note,
        checked_at = now()
  returning expires_at into v_exp;
  return v_exp;
end;
$$;
revoke execute on function public.grant_pro(text, int, text) from public, anon, authenticated;
