begin;
update public.ls_services set active=false where id='alongamento';
update public.ls_schedule set anchor=date '2026-12-01',start_time=time '08:00',end_time=time '18:30',guest_enabled=false,release_ready=false where id;
create or replace function ls_private.monthly_day(p_day date,p_effective date) returns boolean language sql immutable set search_path='' as $$
 select coalesce(p_day>=p_effective and mod(extract(day from p_day)::integer,2)=mod((extract(year from p_day)::integer-extract(year from p_effective)::integer)*12+extract(month from p_day)::integer-extract(month from p_effective)::integer,2),false)
$$;
revoke all on function ls_private.monthly_day(date,date) from public,anon,authenticated;
create or replace function ls_private.available(p_service text,p_day date,p_exclude uuid default null) returns table(start_time time) language sql stable set search_path='' as $$
 with cfg as(select * from public.ls_schedule where id and release_ready and (select booking_enabled from public.ls_release_flags where id) and anchor is not null and step is not null and horizon is not null and hold is not null),
 svc as(select * from public.ls_services where id=p_service and (active or (p_exclude is not null and exists(select 1 from public.ls_bookings b where b.id=p_exclude and b.service_id=p_service))) and duration_minutes is not null),
 candidates as(select (p_day+time '00:00'+make_interval(mins=>m))::time t,(p_day+time '00:00'+make_interval(mins=>m+s.duration_minutes))::time e,m,s.duration_minutes from cfg c cross join svc s cross join lateral generate_series(0,1439,c.step) m
 where p_day between ls_private.local_day() and ls_private.local_day()+c.horizon and m+s.duration_minutes<1440),
 windows as(select c.start_time a,c.end_time b from cfg c where ls_private.monthly_day(p_day,c.anchor)
 union all select e.start_time,e.end_time from public.ls_exceptions e where e.day=p_day and e.kind='open'),
 valid as(select x.t from candidates x where (p_day+x.t) at time zone 'America/Sao_Paulo'>now()
 and not exists(select 1 from public.ls_exceptions e where e.day=p_day and e.kind='closed')
 and not exists(select 1 from generate_series(x.m,x.m+x.duration_minutes-1) z where not exists(select 1 from windows w where z>=extract(epoch from w.a)/60 and z<extract(epoch from w.b)/60))
 and not exists(select 1 from public.ls_exceptions e where e.day=p_day and e.kind='block' and x.t<e.end_time and e.start_time<x.e)
 and not exists(select 1 from public.ls_bookings b where b.day=p_day and b.id is distinct from p_exclude and b.status in('held','pending','confirmed','completed') and (b.status<>'held' or b.expires_at>now()) and x.t<b.end_time and b.start_time<x.e))
 select t from valid order by t
$$;
create or replace function public.ls_book(p_payload jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare c uuid;begin
 c:=ls_private.customer();
 return ls_private.make_booking(p_payload-'hold_only',c,false);
end$$;
revoke execute on function public.ls_book(jsonb) from public,anon;
grant execute on function public.ls_book(jsonb) to authenticated;
notify pgrst,'reload schema';
commit;
