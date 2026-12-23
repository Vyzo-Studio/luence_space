begin;
-- Additional services are empty on deployment. No invented commercial data.
create table ls_private.service_extras (
 id uuid primary key default gen_random_uuid(), name text not null check(char_length(name) between 2 and 100),
 description text not null default '' check(char_length(description)<=2000),
 price_cents integer not null check(price_cents between 0 and 10000000),
 regular_price_cents integer check(regular_price_cents>=price_cents and regular_price_cents<=10000000),
 duration_minutes integer not null check(duration_minutes between 1 and 720),
 primary_ids text[] not null check(cardinality(primary_ids) between 1 and 100),
 weekdays integer[] not null default array[0,1,2,3,4,5,6],
 start_time time not null default '00:00',end_time time not null default '24:00',
 active boolean not null default false, archived_at timestamptz,
 check(start_time<end_time),check(archived_at is null or not active),
 check(cardinality(weekdays) between 1 and 7 and weekdays <@ array[0,1,2,3,4,5,6])
);
alter table ls_private.service_extras enable row level security;
revoke all on ls_private.service_extras from public,anon,authenticated;
alter table public.ls_bookings add column extras_snapshot jsonb not null default '[]' check(jsonb_typeof(extras_snapshot)='array');
create function ls_private.extra_quote(p_service text,p_ids jsonb) returns jsonb language plpgsql stable set search_path='' as $$
declare ids uuid[]; snapshots jsonb; s public.ls_services%rowtype; total_price bigint; total_duration bigint;
begin
 p_ids:=coalesce(p_ids,'[]'::jsonb);
 if jsonb_typeof(p_ids)<>'array' or jsonb_array_length(p_ids)>10 then raise exception 'Invalid extras' using errcode='22023';end if;
 select coalesce(array_agg(v::uuid order by v::uuid),'{}') into ids from jsonb_array_elements_text(p_ids) a(v);
 if cardinality(ids)<>(select count(distinct i) from unnest(ids) i) then raise exception 'Duplicate extra' using errcode='22023';end if;
 select * into s from public.ls_services where id=p_service and duration_minutes is not null;
 if not found then raise exception 'Service unavailable';end if;
 select coalesce(jsonb_agg(jsonb_build_object('id',e.id,'name',e.name,'price_cents',e.price_cents,'duration_minutes',e.duration_minutes,'weekdays',e.weekdays,'start_time',e.start_time,'end_time',e.end_time) order by e.id),'[]'),s.price_cents+coalesce(sum(e.price_cents),0),s.duration_minutes+coalesce(sum(e.duration_minutes),0)
 into snapshots,total_price,total_duration from ls_private.service_extras e where e.id=any(ids) and e.active and e.archived_at is null and p_service=any(e.primary_ids);
 if jsonb_array_length(snapshots)<>cardinality(ids) or total_duration>720 or total_price>10000000 then raise exception 'Incompatible extra selection' using errcode='22023';end if;
 return jsonb_build_object('extras',snapshots,'price_cents',total_price,'duration_minutes',total_duration);
end $$;
create function ls_private.extra_snapshot_ids(p_snapshot jsonb) returns jsonb language sql immutable set search_path='' as $$
 select coalesce(jsonb_agg(x->>'id' order by x->>'id'),'[]') from jsonb_array_elements(p_snapshot) x
$$;
create function ls_private.extra_slots(p_day date,p_duration integer,p_exclude uuid,p_service text,p_snapshot jsonb)
returns table(start_time time) language sql stable set search_path='' as $$
 select a.start_time from ls_private.phase04_slots(p_day,p_duration,p_exclude,p_service) a
 where not exists(select 1 from jsonb_array_elements(p_snapshot) x where not (extract(dow from p_day)::integer in (select value::integer from jsonb_array_elements_text(x->'weekdays'))) or a.start_time<(x->>'start_time')::time or a.start_time+make_interval(mins=>p_duration)>(x->>'end_time')::time)
$$;
revoke all on function ls_private.extra_quote(text,jsonb),ls_private.extra_snapshot_ids(jsonb),ls_private.extra_slots(date,integer,uuid,text,jsonb) from public,anon,authenticated;
create function public.ls_extras(p_service text) returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(to_jsonb(e)-'primary_ids'-'active'-'archived_at' order by e.name),'[]') from ls_private.service_extras e join public.ls_services s on s.id=p_service and s.active and s.archived_at is null where e.active and e.archived_at is null and p_service=any(e.primary_ids)
$$;
create function public.ls_admin_extras() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin perform ls_private.require_admin();perform ls_private.require_feature('admin');return (select coalesce(jsonb_agg(to_jsonb(e) order by e.name),'[]') from ls_private.service_extras e);end $$;
create function public.ls_admin_extra_save(p_payload jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare x jsonb:=p_payload; eid uuid; ids text[]; days integer[]; enabled boolean; archived boolean;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('booking');perform ls_private.lock_studio();
 eid:=nullif(x->>'id','')::uuid;enabled:=coalesce((x->>'active')::boolean,false);archived:=coalesce((x->>'archive')::boolean,false);
 select array_agg(distinct v) into ids from jsonb_array_elements_text(x->'primary_ids') a(v);
 select array_agg(distinct v::integer) into days from jsonb_array_elements_text(x->'weekdays') a(v);
 if ids is null or exists(select 1 from unnest(ids) v where not exists(select 1 from public.ls_services s where s.id=v and s.id<>'alongamento')) then raise exception 'Invalid primary services';end if;
 if eid is null then
 insert into ls_private.service_extras(name,description,price_cents,regular_price_cents,duration_minutes,primary_ids,weekdays,start_time,end_time,active,archived_at)
 values(trim(x->>'name'),coalesce(x->>'description',''),(x->>'price_cents')::int,nullif(x->>'regular_price_cents','')::int,(x->>'duration_minutes')::int,ids,days,(x->>'start_time')::time,(x->>'end_time')::time,enabled,case when archived then now() end) returning id into eid;
 else update ls_private.service_extras set name=trim(x->>'name'),description=coalesce(x->>'description',''),price_cents=(x->>'price_cents')::int,regular_price_cents=nullif(x->>'regular_price_cents','')::int,duration_minutes=(x->>'duration_minutes')::int,primary_ids=ids,weekdays=days,start_time=(x->>'start_time')::time,end_time=(x->>'end_time')::time,active=enabled,archived_at=case when archived then coalesce(archived_at,now()) end where id=eid;
 if not found then raise exception 'Extra not found';end if;end if;
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'extra_save',eid);
 return jsonb_build_object('ok',true,'id',eid);
end $$;
create function public.ls_extra_slots(p_service text,p_day date,p_extra_ids jsonb default '[]',p_booking uuid default null,p_admin boolean default false) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare q jsonb;b public.ls_bookings%rowtype;
begin
 if p_admin then perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('booking');
 else
 if not exists(select 1 from auth.users where id=auth.uid() and email_confirmed_at is not null) then raise exception 'Verified account required' using errcode='42501';end if;
 if not exists(select 1 from public.ls_schedule c cross join public.ls_release_flags f where c.id and f.id and c.release_ready and f.booking_enabled) then return '[]';end if;end if;
 if p_booking is not null then
 select * into b from public.ls_bookings where id=p_booking and service_id=p_service and status in('pending','confirmed') and (p_admin or customer_id=(select id from public.ls_customers where user_id=auth.uid()));
 if not found then raise exception 'Booking unavailable' using errcode='42501';end if;
 q:=jsonb_build_object('duration_minutes',b.duration_minutes,'extras',b.extras_snapshot);
 else
 if not exists(select 1 from public.ls_services where id=p_service and active and archived_at is null and duration_minutes is not null) then return '[]';end if;
 q:=ls_private.extra_quote(p_service,p_extra_ids);
 end if;
 return (select coalesce(jsonb_agg(jsonb_build_object('start_time',to_char(a.start_time,'HH24:MI')) order by a.start_time),'[]') from ls_private.extra_slots(p_day,(q->>'duration_minutes')::int,p_booking,p_service,q->'extras') a);
end $$;
create function public.ls_extra_month(p_service text,p_month date,p_extra_ids jsonb default '[]',p_booking uuid default null) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare rows jsonb; item jsonb; result jsonb:='[]';
begin
 rows:=public.ls_calendar_month(p_service,p_month);
 for item in select value from jsonb_array_elements(rows) loop
 if item->>'state' in ('available','full') then
 item:=item||jsonb_build_object('state',case when jsonb_array_length(public.ls_extra_slots(p_service,(item->>'day')::date,p_extra_ids,p_booking,false))>0 then 'available' else 'full' end);
 end if;result:=result||jsonb_build_array(item);
 end loop;return result;
end $$;
revoke all on function public.ls_extras(text),public.ls_admin_extras(),public.ls_admin_extra_save(jsonb),public.ls_extra_slots(text,date,jsonb,uuid,boolean),public.ls_extra_month(text,date,jsonb,uuid) from public,anon,authenticated;
grant execute on function public.ls_extras(text) to anon,authenticated;
grant execute on function public.ls_admin_extras(),public.ls_admin_extra_save(jsonb),public.ls_extra_slots(text,date,jsonb,uuid,boolean),public.ls_extra_month(text,date,jsonb,uuid) to authenticated;

create or replace function ls_private.make_booking(p jsonb,p_customer uuid,p_admin boolean) returns jsonb language plpgsql set search_path='' as $$
declare q jsonb; s public.ls_services%rowtype; cfg public.ls_schedule%rowtype; b public.ls_bookings%rowtype; d date; t time; rid uuid; line uuid; bal jsonb; plan public.ls_plans%rowtype;
begin
 perform ls_private.lock_studio();perform ls_private.expire_holds();perform ls_private.require_intake(p_customer);if p->>'intake_reconfirmed' is distinct from 'true' then raise exception 'Reconfirm intake before booking' using errcode='42501';end if;
 rid:=(p->>'request_id')::uuid;d:=(p->>'day')::date;t:=(p->>'start_time')::time;
 select * into b from public.ls_bookings where request_id=rid;
 if found then
  if p_customer is not null and b.customer_id=p_customer and b.service_id=p->>'service_id' and b.day=d and b.start_time=t and ls_private.extra_snapshot_ids(b.extras_snapshot)=(select coalesce(jsonb_agg(v order by v),'[]') from jsonb_array_elements_text(coalesce(p->'extra_ids','[]')) z(v)) then return jsonb_build_object('id',b.id,'status',b.status); end if;
  raise exception 'Request conflict';
 end if;
 select * into cfg from public.ls_schedule where id;
 perform ls_private.require_feature('booking');
 if not cfg.release_ready then raise exception 'Schedule not enabled';end if;
 if p_customer is null and not p_admin and not cfg.guest_enabled then raise exception 'Sign in required' using errcode='42501';end if;
 select * into s from public.ls_services where id=p->>'service_id' and (active or (p_admin and nullif(p->>'plan_line_id','') is not null)) and duration_minutes is not null;
 if not found then raise exception 'Service unavailable';end if;
 q:=ls_private.extra_quote(s.id,p->'extra_ids');
 if not exists(select 1 from ls_private.extra_slots(d,(q->>'duration_minutes')::int,null,s.id,q->'extras') a where a.start_time=t) then raise exception 'Slot not available' using errcode='23505';end if;
 if p ? 'plan_line_id' and nullif(p->>'plan_line_id','') is not null then
  if jsonb_array_length(q->'extras')>0 then raise exception 'Extras with plan credit require administrative settlement';end if;
  line:=(p->>'plan_line_id')::uuid;
  select pl.* into plan from public.ls_plans pl join public.ls_plan_lines l on l.plan_id=pl.id where l.id=line and l.service_id=s.id and pl.customer_id=p_customer and pl.claimed and not pl.refunded and pl.valid_until>=d;
  if not found or ls_private.plan_received(plan.id)<plan.agreed_cents then raise exception 'Plan unavailable';end if;
  bal:=ls_private.line_balance(line);if (bal->>'available')::integer<1 then raise exception 'No credits';end if;
 end if;
 insert into public.ls_bookings(customer_id,customer_name,phone,service_id,service_name,price_cents,duration_minutes,day,start_time,end_time,note,status,expires_at,plan_line_id,request_id,intake_reconfirmed_at,extras_snapshot)
 values(p_customer,(select full_name from public.ls_customers where id=p_customer),(select phone from public.ls_customers where id=p_customer),s.id,s.name,(q->>'price_cents')::int,(q->>'duration_minutes')::int,d,t,t+make_interval(mins=>(q->>'duration_minutes')::int),coalesce(p->>'note',''),case when p_admin then 'confirmed' when coalesce((p->>'hold_only')::boolean,false) then 'held' else 'pending' end,case when not p_admin and coalesce((p->>'hold_only')::boolean,false) then now()+make_interval(mins=>cfg.hold) else null end,line,rid,now(),q->'extras') returning * into b;
 if line is not null then insert into public.ls_credit_events(line_id,booking_id,kind) values(line,b.id,'reserve');end if;
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'booking_create',b.id);
 return jsonb_build_object('ok',true,'id',b.id,'status',b.status,'expires_at',b.expires_at);
end$$;

create or replace function public.ls_confirm_hold(p_payload jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare c uuid; b public.ls_bookings%rowtype;
begin
 c:=ls_private.customer();perform ls_private.require_intake(c);perform ls_private.lock_studio();perform ls_private.expire_holds();
 select * into b from public.ls_bookings where id=(p_payload->>'id')::uuid and customer_id=c for update;
 if not found then raise exception 'Hold unavailable';end if;
 if b.status='pending' then return jsonb_build_object('id',b.id,'status',b.status);end if;
 perform ls_private.require_feature('booking');
 if b.status<>'held' or b.expires_at<=now() or not exists(select 1 from public.ls_schedule where id and release_ready) then raise exception 'Hold expired or unavailable';end if;
 if not exists(select 1 from public.ls_services where id=b.service_id and active ) then raise exception 'Service changed; select another slot';end if;
 if nullif(p_payload->>'look_id','') is not null and not exists(select 1 from public.ls_portfolio where id=(p_payload->>'look_id')::uuid and status='published') then raise exception 'Look unavailable';end if;
 if nullif(p_payload->>'inspiration_id','') is not null and not exists(select 1 from public.ls_inspiration where id=(p_payload->>'inspiration_id')::uuid and customer_id=c and removed_at is null) then raise exception 'Inspiration unavailable';end if;
 update public.ls_bookings set status='pending',expires_at=null,customer_name=(select full_name from public.ls_customers where id=c),phone=(select phone from public.ls_customers where id=c),note=coalesce(p_payload->>'note',''),look_id=nullif(p_payload->>'look_id','')::uuid,inspiration_id=nullif(p_payload->>'inspiration_id','')::uuid where id=b.id;
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'confirm_hold',b.id);
 return jsonb_build_object('id',b.id,'status','pending');
end$$;

create or replace function public.ls_hold(p_payload jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare c uuid; customer public.ls_customers%rowtype; old public.ls_bookings%rowtype; b public.ls_bookings%rowtype; result jsonb;
begin
 c:=ls_private.customer();perform ls_private.lock_studio();perform ls_private.expire_holds();
 select * into customer from public.ls_customers where id=c;
 for old in select * from public.ls_bookings where customer_id=c and status='held' and request_id<>(p_payload->>'request_id')::uuid for update loop
  update public.ls_bookings set status='cancelled' where id=old.id;
  if old.plan_line_id is not null then insert into public.ls_credit_events(line_id,booking_id,kind) values(old.plan_line_id,old.id,'release');end if;
 end loop;
 result:=ls_private.make_booking(p_payload||jsonb_build_object('hold_only',true,'customer_name',customer.full_name,'phone',customer.phone,'note',''),c,false);
 select * into b from public.ls_bookings where id=(result->>'id')::uuid and customer_id=c;
 if not found or b.status<>'held' or b.expires_at<=now() then raise exception 'Hold unavailable' using errcode='23505';end if;
 return result||jsonb_build_object('expires_at',b.expires_at,'service_name',b.service_name,'price_cents',b.price_cents,'duration_minutes',b.duration_minutes,'day',b.day,'start_time',to_char(b.start_time,'HH24:MI'),'end_time',to_char(b.end_time,'HH24:MI'),'plan_credit',b.plan_line_id is not null,'extras',b.extras_snapshot);
end $$;

create or replace function public.ls_admin_core(p_action text,p_payload jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare q jsonb; x jsonb:=coalesce(p_payload,'{}'); b public.ls_bookings%rowtype; c public.ls_customers%rowtype; s public.ls_services%rowtype;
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
   if b.customer_id=c.id and b.service_id=x->>'service_id' and b.day=d and b.start_time=t and ls_private.extra_snapshot_ids(b.extras_snapshot)=(select coalesce(jsonb_agg(v order by v),'[]') from jsonb_array_elements_text(coalesce(x->'extra_ids','[]')) z(v)) then return jsonb_build_object('ok',true,'id',b.id,'status',b.status);end if;
   raise exception 'Request conflict' using errcode='23505';
  end if;
  select * into s from public.ls_services where id=x->>'service_id' and active and archived_at is null and duration_minutes is not null;
  if not found then raise exception 'Service unavailable';end if;
  q:=ls_private.extra_quote(s.id,x->'extra_ids');
  if not exists(select 1 from ls_private.extra_slots(d,(q->>'duration_minutes')::int,null,s.id,q->'extras') a where a.start_time=t) then raise exception 'Slot unavailable' using errcode='23505';end if;
  insert into public.ls_bookings(customer_id,customer_name,phone,service_id,service_name,price_cents,duration_minutes,day,start_time,end_time,note,status,request_id,intake_reconfirmed_at,extras_snapshot)
  values(c.id,c.full_name,c.phone,s.id,s.name,(q->>'price_cents')::int,(q->>'duration_minutes')::int,d,t,t+make_interval(mins=>(q->>'duration_minutes')::int),coalesce(x->>'note',''),'confirmed',rid,now(),q->'extras') returning id into v_id;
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
  if not exists(select 1 from ls_private.extra_slots(d,b.duration_minutes,b.id,b.service_id,b.extras_snapshot) a where a.start_time=t) then raise exception 'Slot unavailable' using errcode='23505';end if;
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

create or replace function public.ls_account_action(p_action text,p_payload jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare c uuid;b public.ls_bookings%rowtype;p public.ls_plans%rowtype;code public.ls_codes%rowtype;d date;t time;pid uuid;
begin
 c:=ls_private.customer();perform ls_private.lock_studio();perform ls_private.expire_holds();
 if p_action in('claim') then perform ls_private.require_feature('commercial');end if;
 if p_action in('reschedule','waitlist') then perform ls_private.require_feature('booking');perform ls_private.require_intake(c);end if;if p_action='reschedule' and p_payload->>'intake_reconfirmed' is distinct from 'true' then raise exception 'Reconfirm intake' using errcode='42501';end if;
 if p_action='favorite' then perform ls_private.require_feature('media');end if;
 if p_action='profile' then update public.ls_customers set full_name=p_payload->>'full_name',phone=p_payload->>'phone' where id=c;
 elsif p_action='claim' then
  select * into code from public.ls_codes where digest=extensions.digest(p_payload->>'code','sha256') and used_at is null and revoked_at is null for update;
  if not found then raise exception 'Invalid code';end if;
  select * into p from public.ls_plans where id=code.plan_id and customer_id=c and not claimed and not refunded and valid_until>=ls_private.local_day();
  if not found or ls_private.plan_received(p.id)<>p.agreed_cents then raise exception 'Invalid code';end if;
  update public.ls_codes set used_at=now() where id=code.id;update public.ls_plans set claimed=true where id=p.id;
 elsif p_action in('cancel','reschedule') then
  select bk.* into b from public.ls_bookings bk where bk.id=(p_payload->>'booking_id')::uuid and bk.customer_id=c and bk.status in('pending','confirmed') and (bk.day+bk.start_time) at time zone 'America/Sao_Paulo'>now() for update;
  if not found then raise exception 'Booking unavailable';end if;
  if p_action='cancel' then
   update public.ls_bookings set status='cancelled' where id=b.id;
   if b.plan_line_id is not null then insert into public.ls_credit_events(line_id,booking_id,kind) values(b.plan_line_id,b.id,'release');end if;
  else
   d:=(p_payload->>'day')::date;t:=(p_payload->>'start_time')::time;
   if not exists(select 1 from public.ls_schedule where id and release_ready) then raise exception 'Schedule not enabled';end if;
   if p_payload->>'service_id' is distinct from b.service_id or not exists(select 1 from ls_private.extra_slots(d,b.duration_minutes,b.id,b.service_id,b.extras_snapshot) a where a.start_time=t) then raise exception 'Slot unavailable';end if;
   if b.plan_line_id is not null and not exists(select 1 from public.ls_plan_lines l join public.ls_plans pl on pl.id=l.plan_id where l.id=b.plan_line_id and pl.valid_until>=d and not pl.refunded) then raise exception 'Plan expired';end if;
   if t+make_interval(mins=>b.duration_minutes)<=t then raise exception 'Invalid duration';end if;
   update public.ls_bookings set day=d,start_time=t,end_time=t+make_interval(mins=>b.duration_minutes),intake_reconfirmed_at=now() where id=b.id;
   return jsonb_build_object('ok',true,'id',b.id);
  end if;
 elsif p_action='waitlist' then
 if p_payload->>'consent' is distinct from 'on' or (p_payload->>'first_day')::date<ls_private.local_day() or not exists(select 1 from public.ls_services where id=p_payload->>'service_id' and active) then raise exception 'Invalid waitlist request';end if;
 insert into public.ls_waitlist(customer_id,service_id,first_day,last_day,note) values(c,p_payload->>'service_id',(p_payload->>'first_day')::date,(p_payload->>'last_day')::date,coalesce(p_payload->>'note',''));
 elsif p_action='close_waitlist' then update public.ls_waitlist set status='closed' where id=(p_payload->>'id')::uuid and customer_id=c;
 elsif p_action='remove_inspiration' then update public.ls_inspiration set removed_at=now() where id=(p_payload->>'id')::uuid and customer_id=c and removed_at is null;
 elsif p_action='remove_favorite' then delete from public.ls_favorites where customer_id=c and look_id=(p_payload->>'id')::uuid;
 elsif p_action='favorite' then insert into public.ls_favorites(customer_id,look_id) select c,id from public.ls_portfolio where id=(p_payload->>'id')::uuid and status='published' on conflict do nothing;
 else raise exception 'Unknown action';end if;
 insert into public.ls_audit(actor,action) values(auth.uid(),'account_'||p_action);
 return jsonb_build_object('ok',true);
end$$;

create or replace function public.ls_admin_slots(p_day date,p_service text,p_booking uuid default null) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare dur integer; snap jsonb:='[]';
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('booking');
 if p_booking is not null then
  select duration_minutes,extras_snapshot into dur,snap from public.ls_bookings where id=p_booking and service_id=p_service and status in('pending','confirmed');
 else
  select duration_minutes into dur from public.ls_services where id=p_service and active and archived_at is null;
 end if;
 return (select coalesce(jsonb_agg(jsonb_build_object('start_time',to_char(s.start_time,'HH24:MI')) order by s.start_time),'[]') from ls_private.extra_slots(p_day,dur,p_booking,p_service,snap) s);
end $$;
notify pgrst,'reload schema';
commit;
