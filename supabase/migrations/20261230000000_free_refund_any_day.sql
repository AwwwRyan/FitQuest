-- refund_free_quota gave the try back from today's UTC row only, so a call that crossed midnight UTC
-- (05:30 IST) refunded nothing. Take it from the newest used row of the last 2 days instead.
create or replace function public.refund_free_quota(p_subject text, p_kind text)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.free_ai_usage u set count = u.count - 1
   where (u.subject, u.day, u.kind) = (
     select f.subject, f.day, f.kind from public.free_ai_usage f
      where f.subject = p_subject and f.kind = p_kind and f.count > 0
        and f.day >= (now() at time zone 'UTC')::date - 1
      order by f.day desc limit 1);
$$;
-- create or replace keeps the grants: execute stays with service_role only.
