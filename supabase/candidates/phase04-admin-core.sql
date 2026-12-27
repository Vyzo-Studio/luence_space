-- Phase 04 additive candidate. Test in isolated Supabase before applying to hosted.
begin;
-- Preserve the historical status vocabulary and append only a new outcome.
alter table public.ls_bookings drop constraint ls_bookings_status_check;
alter table public.ls_bookings add constraint ls_bookings_status_check check(status in ('held','pending','confirmed','completed','cancelled','expired','no_show'));
alter table public.ls_schedule add column min_advance_minutes integer not null default 0 check(min_advance_minutes between 0 and 10080);
alter table public.ls_schedule add column working_weekdays integer[] not null default array[0,1,2,3,4,5,6] check(cardinality(working_weekdays)>0 and working_weekdays <@ array[0,1,2,3,4,5,6] and array_position(working_weekdays,null) is null);
alter table public.ls_schedule add column monthly_parity_enabled boolean not null default true;
create table ls_private.recurring_breaks(
 id uuid primary key default gen_random_uuid(), weekdays integer[] not null check(cardinality(weekdays)>0 and weekdays <@ array[0,1,2,3,4,5,6] and array_position(weekdays,null) is null),
 start_time time not null,end_time time not null check(start_time<end_time), first_day date,last_day date,
 reason text not null default '' check(char_length(reason)<=300),check(first_day is null or last_day is null or first_day<=last_day)
);
create table ls_private.service_availability(
 service_id text primary key references public.ls_services(id), weekdays integer[] not null check(cardinality(weekdays)>0 and weekdays <@ array[0,1,2,3,4,5,6] and array_position(weekdays,null) is null),
 start_time time not null,end_time time not null check(start_time<end_time)
);
alter table ls_private.recurring_breaks enable row level security;
alter table ls_private.service_availability enable row level security;
revoke all on ls_private.recurring_breaks,ls_private.service_availability from public,anon,authenticated;
alter table public.ls_services add column regular_price_cents integer check(regular_price_cents is null or regular_price_cents>=price_cents);
alter table public.ls_services add column promotional boolean not null default true;
alter table public.ls_services add column inclusions jsonb not null default '[]'::jsonb check(jsonb_typeof(inclusions)='array');
alter table public.ls_services add column archived_at timestamptz;
update public.ls_services set inclusions='["Esmaltação","Cutilagem russa"]'::jsonb where id in('alongamento','molde-f1','blindagem');

-- Staff-only material is deliberately not added to ls_bookings (customer RPC serializes that row).
create table ls_private.booking_staff_notes(
 booking_id uuid primary key references public.ls_bookings(id),
 note text not null check(char_length(note)<=1000), actor uuid not null references auth.users(id),
 updated_at timestamptz not null default now()
);
create table ls_private.booking_changes(
 id uuid primary key default gen_random_uuid(), booking_id uuid not null references public.ls_bookings(id),
 actor uuid not null references auth.users(id), action text not null check(action in('reschedule','no_show')),
 old_value jsonb not null, new_value jsonb not null, request_id uuid not null unique,
 created_at timestamptz not null default now()
);
alter table ls_private.booking_staff_notes enable row level security;
alter table ls_private.booking_changes enable row level security;
revoke all on ls_private.booking_staff_notes,ls_private.booking_changes from public,anon,authenticated;
-- An archive with no direct grants still benefits from RLS as defense in depth.
do $$ begin
 if to_regclass('ls_private.legacy_recovery_snapshot') is not null then
  execute 'alter table ls_private.legacy_recovery_snapshot enable row level security';
 end if;
end $$;
create index ls_booking_changes_booking_idx on ls_private.booking_changes(booking_id,created_at desc);
create index ls_booking_customer_day_idx on public.ls_bookings(customer_id,day desc,start_time desc);
create index ls_receipts_booking_idx on public.ls_receipts(booking_id) where booking_id is not null;
create index ls_exceptions_day_idx on public.ls_exceptions(day,start_time,end_time);

-- Pure server scheduling primitives: the administrator may inspect working windows
-- even when the public release gate is closed. Every mutation independently checks
-- authorization, intake, feature flags, and the studio advisory transaction lock.
create function ls_private.phase04_windows(p_day date) returns table(a time,b time)
language sql stable set search_path='' as $$
 select s.start_time,s.end_time from public.ls_schedule s
 where s.id and s.anchor is not null and extract(dow from p_day)::integer=any(s.working_weekdays) and (not s.monthly_parity_enabled or ls_private.monthly_day(p_day,s.anchor))
 union all select e.start_time,e.end_time from public.ls_exceptions e where e.day=p_day and e.kind='open'
$$;
create function ls_private.phase04_fits(p_day date,p_start time,p_end time,p_exclude uuid default null,p_service text default null)
returns boolean language sql stable set search_path='' as $$
 select coalesce(p_start<p_end
 and not exists(select 1 from public.ls_exceptions e where e.day=p_day and e.kind='closed')
 and coalesce((select range_agg(int4range(ceil(extract(epoch from w.a))::int,floor(extract(epoch from w.b))::int,'[)')) @>
     int4range(extract(epoch from p_start)::int,extract(epoch from p_end)::int,'[)')
    from ls_private.phase04_windows(p_day) w where w.a<w.b),false)
 and not exists(select 1 from public.ls_exceptions e where e.day=p_day and e.kind='block' and p_start<e.end_time and e.start_time<p_end)
 and not exists(select 1 from ls_private.recurring_breaks r where extract(dow from p_day)::integer=any(r.weekdays)
  and (r.first_day is null or r.first_day<=p_day) and (r.last_day is null or r.last_day>=p_day) and p_start<r.end_time and r.start_time<p_end)
 and not exists(select 1 from ls_private.service_availability r where r.service_id=p_service
   and (not extract(dow from p_day)::integer=any(r.weekdays) or p_start<r.start_time or p_end>r.end_time))
 and not exists(select 1 from public.ls_bookings k where k.day=p_day and k.id is distinct from p_exclude
  and k.status in('held','pending','confirmed','completed') and (k.status<>'held' or k.expires_at>now())
  and p_start<k.end_time and k.start_time<p_end),false)
$$;
create function ls_private.phase04_slots(p_day date,p_duration integer,p_exclude uuid default null,p_service text default null)
returns table(start_time time) language sql stable set search_path='' as $$
 select (time '00:00'+make_interval(mins=>g.m))::time
 from public.ls_schedule c cross join lateral generate_series(0,1439,c.step) g(m)
 where c.id and c.anchor is not null and c.start_time is not null and c.end_time is not null
  and p_duration between 1 and 720 and g.m+p_duration<1440
  and p_day between ls_private.local_day() and ls_private.local_day()+c.horizon
  and (p_day+time '00:00'+make_interval(mins=>g.m)) at time zone 'America/Sao_Paulo'>now()+make_interval(mins=>c.min_advance_minutes)
  and ls_private.phase04_fits(p_day,(time '00:00'+make_interval(mins=>g.m))::time,
       (time '00:00'+make_interval(mins=>g.m+p_duration))::time,p_exclude,p_service)
 order by 1
$$;
create function ls_private.phase04_write_ready() returns void language plpgsql stable set search_path='' as $$
declare n bigint;
begin
 if not exists(select 1 from public.ls_business_settings where id and confirmed) then raise exception 'Confirm business information first';end if;
 -- Do not use an independent admin calendar to bypass reconciliation protecting legacy reservations.
 if to_regclass('public.luence_bookings') is not null then
  execute 'select count(*) from public.luence_bookings where booking_date >= $1 and status in (''pending'',''confirmed'')' into n using ls_private.local_day();
  if n>0 then raise exception 'Reconcile legacy bookings';end if;
 end if;
 if to_regclass('public.luence_blocked_slots') is not null then
  execute 'select count(*) from public.luence_blocked_slots where booking_date >= $1' into n using ls_private.local_day();
  if n>0 then raise exception 'Reconcile legacy blocks';end if;
 end if;
end $$;
revoke all on function ls_private.phase04_write_ready() from public,anon,authenticated;
revoke all on function ls_private.phase04_windows(date),ls_private.phase04_fits(date,time,time,uuid,text),ls_private.phase04_slots(date,integer,uuid,text) from public,anon,authenticated;

create or replace function ls_private.available(p_service text,p_day date,p_exclude uuid default null)
returns table(start_time time) language sql stable set search_path='' as $$
 select a.start_time from public.ls_schedule c join public.ls_services s on s.id=p_service and s.duration_minutes is not null
 cross join lateral ls_private.phase04_slots(p_day,s.duration_minutes,p_exclude,p_service) a
 where c.id and c.release_ready and c.hold is not null and (select booking_enabled from public.ls_release_flags where id)
$$;

create function public.ls_admin_calendar(p_from date,p_to date,p_service text default 'molde-f1') returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare cfg public.ls_schedule%rowtype; dur integer; out jsonb;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 if p_from is null or p_to is null or p_to<p_from or p_to-p_from>30 then raise exception 'Invalid calendar range' using errcode='22023';end if;
 select * into cfg from public.ls_schedule where id;
 select duration_minutes into dur from public.ls_services where id=p_service and active and archived_at is null;
 select coalesce(jsonb_agg(jsonb_build_object('day',d.day,'windows',d.windows,'exceptions',d.exceptions,'breaks',d.breaks,'bookings',d.bookings,'slot_count',jsonb_array_length(d.slots),'slots',d.slots,
 'state',case when d.closed then 'closed' when jsonb_array_length(d.windows)=0 then 'closed' when d.day<ls_private.local_day() then 'past'
 when d.day>ls_private.local_day()+cfg.horizon or dur is null then 'unavailable' when jsonb_array_length(d.slots)=0 then 'full' else 'available' end) order by d.day),'[]') into out
 from (
 select g.day::date as day,
 (select coalesce(jsonb_agg(jsonb_build_object('start_time',w.a,'end_time',w.b) order by w.a),'[]') from ls_private.phase04_windows(g.day::date) w) windows,
 (select coalesce(jsonb_agg(to_jsonb(e) order by e.start_time),'[]') from public.ls_exceptions e where e.day=g.day::date) exceptions,
 (select coalesce(jsonb_agg(to_jsonb(r) order by r.start_time),'[]') from ls_private.recurring_breaks r where extract(dow from g.day::date)::integer=any(r.weekdays) and (r.first_day is null or r.first_day<=g.day::date) and (r.last_day is null or r.last_day>=g.day::date)) breaks,
 (select coalesce(jsonb_agg(to_jsonb(k)-'phone'-'request_id'-'note'-'intake_reconfirmed_at' order by k.start_time),'[]') from public.ls_bookings k where k.day=g.day::date and (k.status<>'held' or k.expires_at>now())) bookings,
 (exists(select 1 from public.ls_exceptions e where e.day=g.day::date and e.kind='closed') or exists(select 1 from ls_private.recurring_breaks r where extract(dow from g.day::date)::integer=any(r.weekdays) and (r.first_day is null or r.first_day<=g.day::date) and (r.last_day is null or r.last_day>=g.day::date) and r.start_time=time '00:00' and r.end_time=time '24:00')) closed,
 (select coalesce(jsonb_agg(to_char(slot.start_time,'HH24:MI') order by slot.start_time),'[]') from ls_private.phase04_slots(g.day::date,dur,null,p_service) slot) slots
 from generate_series(p_from,p_to,interval '1 day') g(day)
 ) d;
 return jsonb_build_object('days',out,'schedule',to_jsonb(cfg),'service_id',p_service,'duration_minutes',dur,
 'waitlist',(select coalesce(jsonb_agg(to_jsonb(w)),'[]') from (select k.id,k.first_day,k.last_day,c.full_name customer_name,c.phone,s.name service_name
 from public.ls_waitlist k join public.ls_customers c on c.id=k.customer_id join public.ls_services s on s.id=k.service_id
 where k.status='open' order by k.first_day limit 100) w));
end $$;

create or replace function public.ls_calendar_month(p_service text,p_month date) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare c public.ls_schedule%rowtype;first_day date;last_day date;d date;st text;out jsonb:='[]'::jsonb;
begin
 if auth.uid() is null or not exists(select 1 from auth.users where id=auth.uid() and email_confirmed_at is not null) then raise exception 'Verified account required' using errcode='42501';end if;
 select * into c from public.ls_schedule where id;
 if p_month is null or p_month<date_trunc('month',ls_private.local_day())::date or p_month>ls_private.local_day()+90 then return out;end if;
 first_day:=date_trunc('month',p_month)::date;last_day:=(first_day+interval '1 month - 1 day')::date;
 for d in select generate_series(first_day,last_day,interval '1 day')::date loop
 st:=case when d<ls_private.local_day() then 'past'
 when not c.release_ready or c.horizon is null or d>ls_private.local_day()+c.horizon or not exists(select 1 from public.ls_services where id=p_service and active and duration_minutes is not null) then 'unavailable'
 when exists(select 1 from public.ls_exceptions where day=d and kind='closed') or not exists(select 1 from ls_private.phase04_windows(d)) or exists(select 1 from ls_private.recurring_breaks r where extract(dow from d)::integer=any(r.weekdays) and (r.first_day is null or r.first_day<=d) and (r.last_day is null or r.last_day>=d) and r.start_time=time '00:00' and r.end_time=time '24:00') then 'closed'
 when exists(select 1 from ls_private.available(p_service,d)) then 'available' else 'full' end;
 out:=out||jsonb_build_array(jsonb_build_object('day',d,'state',st));
 end loop;return out;
end $$;
create function public.ls_admin_slots(p_day date,p_service text,p_booking uuid default null) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare dur integer;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('booking');
 if p_booking is not null then
  select duration_minutes into dur from public.ls_bookings where id=p_booking and service_id=p_service and status in('pending','confirmed');
 else
  select duration_minutes into dur from public.ls_services where id=p_service and active and archived_at is null;
 end if;
 return (select coalesce(jsonb_agg(jsonb_build_object('start_time',to_char(s.start_time,'HH24:MI')) order by s.start_time),'[]') from ls_private.phase04_slots(p_day,dur,p_booking,p_service) s);
end $$;

create function public.ls_admin_booking_detail(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare b public.ls_bookings%rowtype;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 select * into b from public.ls_bookings where id=p_id;
 if not found then raise exception 'Booking not found';end if;
 return jsonb_build_object('booking',to_jsonb(b)-'request_id',
  'staff_note',(select note from ls_private.booking_staff_notes where booking_id=b.id),
  'changes',(select coalesce(jsonb_agg(to_jsonb(c)-'request_id'-'actor' order by c.created_at desc),'[]') from ls_private.booking_changes c where c.booking_id=b.id),
  'receipts',(select coalesce(jsonb_agg(to_jsonb(r)-'request_id' order by r.created_at),'[]') from public.ls_receipts r where r.booking_id=b.id),
  'intake',(select jsonb_build_object('answer',i.answer,'reviewed',i.reviewed,'restrictions',i.restrictions,'current',i.policy_version=p.version,'withdrawn',i.withdrawn_at is not null)
   from ls_private.intake i cross join ls_private.intake_policy p where i.customer_id=b.customer_id and i.withdrawn_at is null and p.responsible=auth.uid()));
end $$;

create function public.ls_admin_services() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 return (select coalesce(jsonb_agg(to_jsonb(s) order by sort_order,name),'[]') from public.ls_services s);
end $$;
create or replace function public.ls_catalog() returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(to_jsonb(s)-'archived_at' order by sort_order,id),'[]') from public.ls_services s where active and archived_at is null
$$;

create function public.ls_admin_customers(p_search text default '',p_page integer default 0,p_size integer default 25) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare q text:=trim(coalesce(p_search,''));n bigint;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 if p_page is null or p_size is null or p_page not between 0 and 10000 or p_size not between 1 and 100 or char_length(q)>160 then raise exception 'Invalid page';end if;
 select count(*) into n from public.ls_customers c where q='' or strpos(lower(c.full_name),lower(q))>0 or strpos(c.phone,q)>0;
 return jsonb_build_object('total',n,'page',p_page,'size',p_size,'rows',
 (select coalesce(jsonb_agg(to_jsonb(r) order by r.full_name,r.id),'[]') from
  (select c.id,c.full_name,c.phone,c.preferences,c.created_at,c.user_id is not null linked,
   (select count(*) from public.ls_bookings k where k.customer_id=c.id and k.status='completed') completed
   from public.ls_customers c where q='' or strpos(lower(c.full_name),lower(q))>0 or strpos(c.phone,q)>0
   order by c.full_name,c.id limit p_size offset (p_page::bigint*p_size)) r));
end $$;
create function public.ls_admin_customer_detail(p_id uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 if not exists(select 1 from public.ls_customers where id=p_id) then raise exception 'Customer not found';end if;
 return jsonb_build_object('customer',(select to_jsonb(c)-'user_id'||jsonb_build_object('linked',c.user_id is not null) from public.ls_customers c where id=p_id),
 'bookings',(select coalesce(jsonb_agg(to_jsonb(k)-'phone'-'request_id' order by k.day desc,k.start_time desc),'[]') from (select * from public.ls_bookings where customer_id=p_id and status<>'held' order by day desc,start_time desc limit 100) k),
 'plans',(select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'title',p.title,'agreed_cents',p.agreed_cents) order by p.created_at desc),'[]') from public.ls_plans p where p.customer_id=p_id));
end $$;

create function public.ls_admin_overview() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare d date:=ls_private.local_day(); m date:=date_trunc('month',d)::date; work_minutes integer; occupied_minutes integer;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 select count(*),count(*) filter(where exists(select 1 from public.ls_bookings b where b.day=d and b.status in('held','pending','confirmed','completed') and (b.status<>'held' or b.expires_at>now()) and tm.t>=b.start_time and tm.t<b.end_time))
 into work_minutes,occupied_minutes from (select (time '00:00'+make_interval(mins=>q.m))::time t from generate_series(0,1439) q(m)) tm
 where exists(select 1 from ls_private.phase04_windows(d) w where tm.t>=w.a and tm.t<w.b)
 and not exists(select 1 from public.ls_exceptions e where e.day=d and (e.kind='closed' or e.kind='block' and tm.t>=e.start_time and tm.t<e.end_time))
 and not exists(select 1 from ls_private.recurring_breaks r where extract(dow from d)::integer=any(r.weekdays) and (r.first_day is null or r.first_day<=d) and (r.last_day is null or r.last_day>=d) and tm.t>=r.start_time and tm.t<r.end_time);
 return jsonb_build_object(
 'working_minutes',work_minutes,'occupied_minutes',occupied_minutes,
 'f1_slots_today',(select count(*) from public.ls_services s cross join lateral ls_private.phase04_slots(d,s.duration_minutes,null,s.id) where s.id='molde-f1' and s.active),
 'today_count',(select count(*) from public.ls_bookings where day=d and status in('pending','confirmed','completed','no_show','cancelled')),
 'upcoming_count',(select count(*) from public.ls_bookings where (day+start_time) at time zone 'America/Sao_Paulo'>now() and status in('pending','confirmed')),
 'pending_count',(select count(*) from public.ls_bookings where day>=d and status='pending'),
 'confirmed_today',(select count(*) from public.ls_bookings where day=d and status='confirmed'),
 'completed_today',(select count(*) from public.ls_bookings where day=d and status='completed'),
 'cancelled_today',(select count(*) from public.ls_bookings where day=d and status='cancelled'),
 'absent_today',(select count(*) from public.ls_bookings where day=d and status='no_show'),
 'customer_count',(select count(*) from public.ls_customers),
 'new_customers_month',(select count(*) from public.ls_customers where (created_at at time zone 'America/Sao_Paulo')::date>=m),
 'returning_customers',(select count(*) from (select customer_id from public.ls_bookings where status='completed' and customer_id is not null group by customer_id having count(*)>=2) r),
 'expected_today',(select coalesce(sum(coalesce(negotiated_cents,price_cents)),0) from public.ls_bookings where day=d and status in('pending','confirmed','completed') and plan_line_id is null),
 'received_today',(select coalesce(sum(amount_cents),0) from public.ls_receipts where (created_at at time zone 'America/Sao_Paulo')::date=d),
 'received_month',(select coalesce(sum(amount_cents),0) from public.ls_receipts where (created_at at time zone 'America/Sao_Paulo')::date between m and d),
 'refunds_month',(select coalesce(sum(amount_cents),0) from public.ls_refunds where (created_at at time zone 'America/Sao_Paulo')::date between m and d),
 'expenses_month',(select coalesce(sum(amount_cents),0) from public.ls_expenses where (created_at at time zone 'America/Sao_Paulo')::date between m and d),
 'pending_cents',(select coalesce(sum(greatest(coalesce(b.negotiated_cents,b.price_cents)-(select coalesce(sum(r.amount_cents),0) from public.ls_receipts r where r.booking_id=b.id),0)),0) from public.ls_bookings b where b.status in('confirmed','completed') and b.plan_line_id is null),
 'bookings',(select coalesce(jsonb_agg(to_jsonb(b)-'phone'-'request_id'-'note' order by day,start_time),'[]') from (select * from public.ls_bookings where (day+start_time) at time zone 'America/Sao_Paulo'>now() and status in('pending','confirmed') order by day,start_time limit 20)b)
 );
end $$;

create function public.ls_admin_core(p_action text,p_payload jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare x jsonb:=coalesce(p_payload,'{}'); b public.ls_bookings%rowtype; c public.ls_customers%rowtype; s public.ls_services%rowtype;
 e public.ls_exceptions%rowtype; old_e public.ls_exceptions%rowtype; v_id uuid; rid uuid; d date; t time; en time; k text;
 service text; nm text; ph text; pref text; p_price integer; p_regular integer; dur integer; ord integer; incl jsonb; promo boolean; enabled boolean; archived boolean;
 prior ls_private.booking_changes%rowtype; old_val jsonb; new_val jsonb;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 perform ls_private.lock_studio();perform ls_private.expire_holds();
 if p_action in('reschedule','manual_booking','no_show','edit_exception','service_save') then perform ls_private.require_feature('booking');end if;
 if p_action='manual_booking' then
  perform ls_private.phase04_write_ready();
  rid:=(x->>'request_id')::uuid;d:=(x->>'day')::date;t:=(x->>'start_time')::time;
  if rid is null or d is null or t is null then raise exception 'Missing booking fields';end if;
  select * into c from public.ls_customers where id=(x->>'customer_id')::uuid;
  if not found then raise exception 'Customer not found';end if;
  perform ls_private.require_intake(c.id);
  if x->>'intake_reconfirmed' is distinct from 'true' then raise exception 'Reconfirm intake' using errcode='42501';end if;
  select * into b from public.ls_bookings where request_id=rid;
  if found then
   if b.customer_id=c.id and b.service_id=x->>'service_id' and b.day=d and b.start_time=t then return jsonb_build_object('ok',true,'id',b.id,'status',b.status);end if;
   raise exception 'Request conflict' using errcode='23505';
  end if;
  select * into s from public.ls_services where id=x->>'service_id' and active and archived_at is null and duration_minutes is not null;
  if not found or not exists(select 1 from ls_private.phase04_slots(d,s.duration_minutes,null,s.id) a where a.start_time=t) then raise exception 'Slot unavailable' using errcode='23505';end if;
  insert into public.ls_bookings(customer_id,customer_name,phone,service_id,service_name,price_cents,duration_minutes,day,start_time,end_time,note,status,request_id,intake_reconfirmed_at)
  values(c.id,c.full_name,c.phone,s.id,s.name,s.price_cents,s.duration_minutes,d,t,t+make_interval(mins=>s.duration_minutes),coalesce(x->>'note',''),'confirmed',rid,now()) returning id into v_id;
 elsif p_action='reschedule' then
  perform ls_private.phase04_write_ready();
  v_id:=(x->>'id')::uuid;rid:=(x->>'request_id')::uuid;d:=(x->>'day')::date;t:=(x->>'start_time')::time;
  if rid is null or d is null or t is null then raise exception 'Missing reschedule fields';end if;
  select * into prior from ls_private.booking_changes where request_id=rid;
  if found then
   if prior.action='reschedule' and prior.booking_id=v_id and prior.new_value->>'day'=d::text and prior.new_value->>'start_time'=t::text then return jsonb_build_object('ok',true,'id',v_id);end if;
   raise exception 'Request conflict' using errcode='23505';
  end if;
  select * into b from public.ls_bookings where id=v_id and status in('pending','confirmed') for update;
  if not found or (b.day+b.start_time) at time zone 'America/Sao_Paulo'<=now() then raise exception 'Booking cannot be rescheduled';end if;
  if (x->>'expected_day')::date is distinct from b.day or (x->>'expected_start')::time is distinct from b.start_time then raise exception 'Booking changed' using errcode='23505';end if;
  perform ls_private.require_intake(b.customer_id);
  if x->>'intake_reconfirmed' is distinct from 'true' then raise exception 'Reconfirm intake' using errcode='42501';end if;
  if not exists(select 1 from ls_private.phase04_slots(d,b.duration_minutes,b.id,b.service_id) a where a.start_time=t) then raise exception 'Slot unavailable' using errcode='23505';end if;
  if b.plan_line_id is not null and not exists(select 1 from public.ls_plan_lines l join public.ls_plans p on p.id=l.plan_id where l.id=b.plan_line_id and p.valid_until>=d and not p.refunded) then raise exception 'Plan expired';end if;
  old_val:=jsonb_build_object('day',b.day,'start_time',b.start_time,'end_time',b.end_time);
  en:=t+make_interval(mins=>b.duration_minutes);new_val:=jsonb_build_object('day',d,'start_time',t,'end_time',en);
  update public.ls_bookings set day=d,start_time=t,end_time=en,intake_reconfirmed_at=now() where id=b.id;
  insert into ls_private.booking_changes(booking_id,actor,action,old_value,new_value,request_id) values(b.id,auth.uid(),'reschedule',old_val,new_val,rid);
 elsif p_action='no_show' then
  v_id:=(x->>'id')::uuid;rid:=(x->>'request_id')::uuid;
  if rid is null then raise exception 'Missing request';end if;
  select * into b from public.ls_bookings where id=v_id for update;
  if not found then raise exception 'Booking not found';end if;
  if b.status='no_show' then return jsonb_build_object('ok',true,'id',b.id);end if;
  if b.status not in('pending','confirmed') or (b.day+b.end_time) at time zone 'America/Sao_Paulo'>now() then raise exception 'Absence only after appointment end';end if;
  -- Credit consumption/refund policy has not been approved. Never silently consume or release a contracted credit.
  if b.plan_line_id is not null then raise exception 'Absence policy for plan credits requires approval';end if;
  update public.ls_bookings set status='no_show',expires_at=null where id=b.id;
  insert into ls_private.booking_changes(booking_id,actor,action,old_value,new_value,request_id)
  values(b.id,auth.uid(),'no_show',jsonb_build_object('status',b.status),jsonb_build_object('status','no_show'),rid);
 elsif p_action='staff_note' then
  v_id:=(x->>'id')::uuid;
  if not exists(select 1 from public.ls_bookings where id=v_id) then raise exception 'Booking not found';end if;
  insert into ls_private.booking_staff_notes(booking_id,note,actor) values(v_id,coalesce(x->>'note',''),auth.uid())
  on conflict(booking_id) do update set note=excluded.note,actor=excluded.actor,updated_at=now();
 elsif p_action='edit_exception' then
  v_id:=(x->>'id')::uuid;d:=(x->>'day')::date;k:=x->>'kind';
  if d is null or k is null or k not in('open','block','closed') then raise exception 'Invalid exception';end if;
  t:=case when k='closed' then time '00:00' else (x->>'start_time')::time end;
  en:=case when k='closed' then time '24:00' else (x->>'end_time')::time end;
  if t is null or en is null or t>=en or extract(second from t)<>0 or extract(second from en)<>0 then raise exception 'Invalid interval';end if;
  select * into old_e from public.ls_exceptions where id=v_id for update;
  if not found then raise exception 'Exception not found';end if;
  update public.ls_exceptions set day=d,kind=k,start_time=t,end_time=en,reason=coalesce(x->>'reason','') where id=v_id;
  -- Check every affected future active booking against the new windows, ignoring only itself.
  if exists(select 1 from public.ls_bookings kb where kb.day in(old_e.day,d) and kb.day>=ls_private.local_day()
   and kb.status in('held','pending','confirmed') and (kb.status<>'held' or kb.expires_at>now())
   and not ls_private.phase04_fits(kb.day,kb.start_time,kb.end_time,kb.id,kb.service_id)) then raise exception 'Reconcile conflicting booking before modifying exception' using errcode='23505';end if;
 elsif p_action='customer_save' then
  v_id:=nullif(x->>'id','')::uuid;nm:=trim(coalesce(x->>'full_name',''));ph:=x->>'phone';pref:=coalesce(x->>'preferences','');
  if char_length(nm) not between 3 and 160 or ph is null or ph !~ '^\+55[0-9]{10,11}$' or char_length(pref)>1000 then raise exception 'Invalid contact fields';end if;
  if exists(select 1 from public.ls_customers cc where cc.phone=ph and cc.id is distinct from v_id) then raise exception 'Contact already exists; reconcile manually' using errcode='23505';end if;
  if v_id is null then insert into public.ls_customers(full_name,phone,preferences) values(nm,ph,pref) returning id into v_id;
  else
   update public.ls_customers set full_name=nm,phone=ph,preferences=pref where id=v_id;
   if not found then raise exception 'Customer not found';end if;
  end if;
 elsif p_action='service_save' then
  service:=nullif(x->>'id','');nm:=trim(coalesce(x->>'name',''));p_price:=(x->>'price_cents')::integer;p_regular:=nullif(x->>'regular_price_cents','')::integer;
  dur:=nullif(x->>'duration_minutes','')::integer;ord:=(x->>'sort_order')::integer;incl:=coalesce(x->'inclusions','[]');
  promo:=coalesce((x->>'promotional')::boolean,false);enabled:=coalesce((x->>'active')::boolean,false);archived:=coalesce((x->>'archive')::boolean,false);
  if char_length(nm) not between 2 and 100 or p_price is null or p_price<=0 or p_price>10000000
   or p_regular is not null and (p_regular<p_price or p_regular>10000000)
   or dur is not null and dur not between 1 and 720 or ord is null or ord not between 0 and 10000
   or char_length(coalesce(x->>'description',''))>2000 or jsonb_typeof(incl)<>'array' or jsonb_array_length(incl)>20
   or exists(select 1 from jsonb_array_elements(incl) z(v) where jsonb_typeof(z.v)<>'string' or char_length(z.v#>>'{}') not between 1 and 100)
   then raise exception 'Invalid service fields';end if;
  if archived and enabled then raise exception 'Archived service cannot be active';end if;
  if service='alongamento' and enabled then raise exception 'Retired service cannot be reactivated';end if;
  if service is null then
   service:='service-'||gen_random_uuid()::text;
   insert into public.ls_services(id,name,price_cents,regular_price_cents,duration_minutes,description,active,sort_order,promotional,inclusions,archived_at)
   values(service,nm,p_price,p_regular,dur,coalesce(x->>'description',''),enabled,ord,promo,incl,case when archived then now() else null end);
  else
   update public.ls_services set name=nm,price_cents=p_price,regular_price_cents=p_regular,duration_minutes=dur,description=coalesce(x->>'description',''),active=enabled,
    sort_order=ord,promotional=promo,inclusions=incl,archived_at=case when archived then coalesce(archived_at,now()) else null end where id=service;
   if not found then raise exception 'Service not found';end if;
  end if;
  insert into public.ls_audit(actor,action) values(auth.uid(),'phase04_service_save');
  return jsonb_build_object('ok',true,'id',service);
 else raise exception 'Unknown action';end if;
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'phase04_'||p_action,v_id);
 return jsonb_build_object('ok',true,'id',v_id);
end $$;
create function public.ls_admin_rules() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 return jsonb_build_object('schedule',(select to_jsonb(s) from public.ls_schedule s where id),
 'breaks',(select coalesce(jsonb_agg(to_jsonb(b) order by start_time),'[]') from ls_private.recurring_breaks b),
 'services',(select coalesce(jsonb_agg(to_jsonb(r)),'[]') from ls_private.service_availability r));
end $$;
create function public.ls_admin_rule_action(p_action text,p_payload jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare x jsonb:=coalesce(p_payload,'{}'); days integer[]; a time;z time; fid date;lid date;v_id uuid;service text;advance_minutes integer;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('booking');perform ls_private.lock_studio();perform ls_private.expire_holds();
 if p_action in('schedule_rules','break_save','service_rule_save') then
  if jsonb_typeof(x->'weekdays') is distinct from 'array' then raise exception 'Invalid weekdays';end if;
  select array_agg(distinct v::integer order by v::integer) into days from jsonb_array_elements_text(x->'weekdays') q(v);
  if days is null or not days <@ array[0,1,2,3,4,5,6] or array_position(days,null) is not null then raise exception 'Invalid weekdays';end if;
 end if;
 if p_action in('break_save','service_rule_save') then
  a:=case when p_action='break_save' and x->>'full_day'='true' then time '00:00' else (x->>'start_time')::time end;z:=case when p_action='break_save' and x->>'full_day'='true' then time '24:00' else (x->>'end_time')::time end;
  if a is null or z is null or z<=a or extract(second from a)<>0 or extract(second from z)<>0 then raise exception 'Invalid interval';end if;
 end if;
 case p_action
 when 'schedule_rules' then
  if x->>'confirmed' is distinct from 'true' then raise exception 'Confirmation required';end if;
  advance_minutes:=(x->>'min_advance_minutes')::integer;
  if advance_minutes is null or advance_minutes not between 0 and 10080 then raise exception 'Invalid advance period';end if;
  update public.ls_schedule set working_weekdays=days,monthly_parity_enabled=coalesce((x->>'monthly_parity_enabled')::boolean,true),min_advance_minutes=advance_minutes where id;
 when 'break_save' then
  v_id:=nullif(x->>'id','')::uuid;fid:=nullif(x->>'first_day','')::date;lid:=nullif(x->>'last_day','')::date;
  if fid is not null and lid is not null and lid<fid then raise exception 'Invalid date range';end if;
  if v_id is null then insert into ls_private.recurring_breaks(weekdays,start_time,end_time,first_day,last_day,reason) values(days,a,z,fid,lid,coalesce(x->>'reason','')) returning id into v_id;
  else update ls_private.recurring_breaks set weekdays=days,start_time=a,end_time=z,first_day=fid,last_day=lid,reason=coalesce(x->>'reason','') where id=v_id;if not found then raise exception 'Break not found';end if;end if;
 when 'break_remove' then
  v_id:=(x->>'id')::uuid;delete from ls_private.recurring_breaks where id=v_id;if not found then raise exception 'Break not found';end if;
 when 'service_rule_save' then
  service:=x->>'service_id';
  if not exists(select 1 from public.ls_services s where s.id=service) then raise exception 'Service not found';end if;
  insert into ls_private.service_availability(service_id,weekdays,start_time,end_time) values(service,days,a,z)
  on conflict(service_id) do update set weekdays=excluded.weekdays,start_time=excluded.start_time,end_time=excluded.end_time;
 when 'service_rule_remove' then
  delete from ls_private.service_availability where service_id=x->>'service_id';
 else raise exception 'Unknown action';end case;
 if p_action in('schedule_rules','break_save','service_rule_save') and exists(select 1 from public.ls_bookings b
  where b.day>=ls_private.local_day() and b.status in('held','pending','confirmed') and (b.status<>'held' or b.expires_at>now())
  and not ls_private.phase04_fits(b.day,b.start_time,b.end_time,b.id,b.service_id)) then
  raise exception 'Reconcile conflicting booking before modifying exception' using errcode='23505';
 end if;
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'phase04_'||p_action,v_id);
 return jsonb_build_object('ok',true,'id',v_id);
end $$;
revoke all on function public.ls_admin_rules(),public.ls_admin_rule_action(text,jsonb) from public,anon,authenticated;
grant execute on function public.ls_admin_rules(),public.ls_admin_rule_action(text,jsonb) to authenticated;

revoke all on function public.ls_admin_calendar(date,date,text),public.ls_admin_slots(date,text,uuid),public.ls_admin_booking_detail(uuid),
 public.ls_admin_services(),public.ls_admin_customers(text,integer,integer),public.ls_admin_customer_detail(uuid),public.ls_admin_overview(),public.ls_admin_core(text,jsonb) from public,anon,authenticated;
grant execute on function public.ls_admin_calendar(date,date,text),public.ls_admin_slots(date,text,uuid),public.ls_admin_booking_detail(uuid),
 public.ls_admin_services(),public.ls_admin_customers(text,integer,integer),public.ls_admin_customer_detail(uuid),public.ls_admin_overview(),public.ls_admin_core(text,jsonb) to authenticated;
notify pgrst,'reload schema';
commit;
