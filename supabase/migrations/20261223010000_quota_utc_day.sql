-- Security review fix: the quota day was taken from profiles.timezone, which the user can edit,
-- so switching zones gave extra days of quota. Key it on the UTC date instead.
create or replace function public.take_ai_quota(p_user uuid, p_kind text, p_limit int)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count int;
begin
  insert into public.ai_usage as u (user_id, day, kind, count)
  values (p_user, (now() at time zone 'UTC')::date, p_kind, 1)
  on conflict (user_id, day, kind)
    do update set count = u.count + 1 where u.count < p_limit
  returning u.count into v_count;
  return v_count is not null;
end;
$$;

create or replace function public.refund_ai_quota(p_user uuid, p_kind text)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.ai_usage set count = greatest(count - 1, 0)
   where user_id = p_user and kind = p_kind and day = (now() at time zone 'UTC')::date;
$$;
-- create or replace keeps the existing grants (service_role only).
