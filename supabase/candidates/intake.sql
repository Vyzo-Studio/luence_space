begin;
-- Sensitive fields never enter the public customer profile, booking note, or audit log.
create table ls_private.intake_policy(
 id boolean primary key default true check(id), version uuid not null default gen_random_uuid(), terms text not null, privacy_notice text not null,
 responsible uuid not null references auth.users(id), approved_at timestamptz not null default now(),
 check(char_length(terms) between 30 and 12000),check(char_length(privacy_notice) between 30 and 12000)
);
create table ls_private.intake(
 customer_id uuid primary key references public.ls_customers(id), first_name text not null,last_name text not null,
 policy_version uuid not null, answer text not null check(answer in('no','yes','unknown','private')),
 restrictions text not null default '' check(char_length(restrictions)<=500), health_consent boolean not null,
 reviewed boolean not null default false, reviewed_at timestamptz, updated_at timestamptz not null default now(), withdrawn_at timestamptz
);
create table ls_private.intake_consents(
 id uuid primary key default gen_random_uuid(),user_id uuid not null references auth.users(id),policy_version uuid not null,
 terms_accepted boolean not null,privacy_ack boolean not null,risk_ack boolean not null,health_consent boolean not null,adult_attested boolean not null,
 recorded_at timestamptz not null default now(),withdrawal boolean not null default false
);
alter table ls_private.intake_policy enable row level security;
alter table ls_private.intake enable row level security;
alter table ls_private.intake_consents enable row level security;
revoke all on ls_private.intake_policy,ls_private.intake,ls_private.intake_consents from public,anon,authenticated;
create function ls_private.require_intake(c uuid) returns void language plpgsql stable set search_path='' as $$
begin
 if c is null or not exists(select 1 from public.ls_customers u join auth.users au on au.id=u.user_id join ls_private.intake i on i.customer_id=u.id join ls_private.intake_policy p on p.version=i.policy_version where u.id=c and au.email_confirmed_at is not null and i.withdrawn_at is null and (i.answer='no' or i.reviewed)) then
 raise exception 'Verified customer and current intake required' using errcode='42501';end if;
end$$;
create function public.ls_intake(p_action text,p_payload jsonb default '{}'::jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare c uuid; x jsonb:=coalesce(p_payload,'{}'::jsonb); pol ls_private.intake_policy%rowtype; old ls_private.intake%rowtype; n text;l text;ph text;ans text;restr text;hc boolean;ready boolean;
begin
 perform ls_private.require_feature('account');
 if auth.uid() is null or not exists(select 1 from auth.users where id=auth.uid() and email_confirmed_at is not null) then raise exception 'Verified email required' using errcode='42501';end if;
 select * into pol from ls_private.intake_policy where id;
 select id into c from public.ls_customers where user_id=auth.uid();
 select * into old from ls_private.intake where customer_id=c;
 if p_action='read' then
 return jsonb_build_object('policy_ready',pol.version is not null,'version',pol.version,'terms',pol.terms,'privacy_notice',pol.privacy_notice,'ready',coalesce(old.policy_version=pol.version and old.withdrawn_at is null and (old.answer='no' or old.reviewed),false),'first_name',old.first_name,'last_name',old.last_name,'pending_review',coalesce(old.policy_version=pol.version and old.withdrawn_at is null and old.answer<>'no' and not old.reviewed,false));
 end if;
 if p_action='withdraw' then
 if c is null or old.customer_id is null then raise exception 'No intake';end if;
 update ls_private.intake set answer='private',restrictions='',health_consent=false,reviewed=false,reviewed_at=null,withdrawn_at=now() where customer_id=c;
 insert into ls_private.intake_consents(user_id,policy_version,terms_accepted,privacy_ack,risk_ack,health_consent,adult_attested,withdrawal) values(auth.uid(),old.policy_version,false,false,false,false,false,true);
 return jsonb_build_object('ok',true);
 end if;
 if p_action<>'save' or pol.version is null or x->>'version' is distinct from pol.version::text then raise exception 'Approved policy required';end if;
 if x->>'terms' is distinct from 'true' or x->>'privacy' is distinct from 'true' or x->>'risk' is distinct from 'true' or x->>'adult' is distinct from 'true' then raise exception 'Required acknowledgments missing';end if;
 n:=regexp_replace(trim(coalesce(x->>'first_name','')),'[[:space:]]+',' ','g');l:=regexp_replace(trim(coalesce(x->>'last_name','')),'[[:space:]]+',' ','g');ph:=x->>'phone';ans:=x->>'answer';hc:=coalesce((x->>'health_consent')::boolean,false);
 if char_length(n) not between 1 and 79 or char_length(l) not between 1 and 79 or ph is null or ph !~ '^\+55[0-9]{10,11}$' or ans is null or ans not in('no','yes','unknown','private') then raise exception 'Invalid intake fields';end if;
 if not hc then ans:='private';end if;
 restr:=case when ans='yes' and hc then trim(coalesce(x->>'restrictions','')) else '' end;
 if char_length(restr)>500 then raise exception 'Restrictions too long';end if;
 insert into public.ls_customers(user_id,full_name,phone) values(auth.uid(),n||' '||l,ph) on conflict(user_id) do update set full_name=excluded.full_name,phone=excluded.phone returning id into c;
 -- A changed questionnaire requires new review; repeated unchanged response retains review.
 ready:=coalesce(old.policy_version=pol.version and old.withdrawn_at is null and old.answer=ans and old.restrictions=restr and old.health_consent=hc and old.reviewed,false);
 insert into ls_private.intake(customer_id,first_name,last_name,policy_version,answer,restrictions,health_consent,reviewed,reviewed_at)
 values(c,n,l,pol.version,ans,restr,hc,ready,case when ready then old.reviewed_at else null end)
 on conflict(customer_id) do update set first_name=excluded.first_name,last_name=excluded.last_name,policy_version=excluded.policy_version,answer=excluded.answer,restrictions=excluded.restrictions,health_consent=excluded.health_consent,reviewed=excluded.reviewed,reviewed_at=excluded.reviewed_at,withdrawn_at=null,updated_at=now();
 insert into ls_private.intake_consents(user_id,policy_version,terms_accepted,privacy_ack,risk_ack,health_consent,adult_attested) values(auth.uid(),pol.version,true,true,true,hc,true);
 return jsonb_build_object('ready',ans='no' or ready,'pending_review',ans<>'no' and not ready);
end$$;
create function public.ls_intake_admin(p_action text,p_payload jsonb default '{}'::jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare p ls_private.intake_policy%rowtype;x jsonb:=coalesce(p_payload,'{}'::jsonb);
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 select * into p from ls_private.intake_policy where id;
 if p_action='configure' then
 if p.responsible is not null and p.responsible<>auth.uid() then raise exception 'Responsible professional required' using errcode='42501';end if;
 if x->>'legal_review' is distinct from 'true' or not exists(select 1 from public.ls_business_settings where id and confirmed) then raise exception 'Legal review and confirmed controller/retention required';end if;
 insert into ls_private.intake_policy(id,terms,privacy_notice,responsible) values(true,x->>'terms',x->>'privacy_notice',auth.uid())
 on conflict(id) do update set version=gen_random_uuid(),terms=excluded.terms,privacy_notice=excluded.privacy_notice,approved_at=now();
 return jsonb_build_object('ok',true);
 end if;
 if p.version is null then return jsonb_build_object('configured',false,'queue','[]'::jsonb);end if;
 if p.responsible<>auth.uid() then raise exception 'Responsible professional required' using errcode='42501';end if;
 if p_action='review' then
 if x->>'reviewed' is distinct from 'true' then raise exception 'Explicit professional review required';end if;
 update ls_private.intake set reviewed=true,reviewed_at=now() where customer_id=(x->>'customer_id')::uuid and policy_version=p.version and withdrawn_at is null;
 if not found then raise exception 'Intake unavailable';end if;return jsonb_build_object('ok',true);
 elsif p_action='read' then
 return jsonb_build_object('configured',true,'version',p.version,'queue',(select coalesce(jsonb_agg(jsonb_build_object('customer_id',i.customer_id,'name',c.full_name,'answer',i.answer,'restrictions',i.restrictions,'reviewed',i.reviewed)),'[]') from ls_private.intake i join public.ls_customers c on c.id=i.customer_id where i.policy_version=p.version and i.answer<>'no' and not i.reviewed and i.withdrawn_at is null));
 end if;raise exception 'Invalid action';
end$$;
create function public.ls_booking_clients() returns jsonb language plpgsql security definer set search_path='' as $$
begin perform ls_private.require_admin();perform ls_private.require_feature('admin');
 return (select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'name',c.full_name,'legacy_lines',(select coalesce(jsonb_agg(jsonb_build_object('id',l.id,'service',l.service_name)),'[]') from public.ls_plan_lines l join public.ls_plans p on p.id=l.plan_id where p.customer_id=c.id and p.claimed and not p.refunded and p.valid_until>=ls_private.local_day() and l.service_id='alongamento' and ls_private.plan_received(p.id)=p.agreed_cents and (ls_private.line_balance(l.id)->>'available')::integer>0))),'[]') from public.ls_customers c join auth.users u on u.id=c.user_id where u.email_confirmed_at is not null);
end$$;
revoke all on function ls_private.require_intake(uuid),public.ls_intake(text,jsonb),public.ls_intake_admin(text,jsonb),public.ls_booking_clients() from public,anon,authenticated;
grant execute on function public.ls_intake(text,jsonb),public.ls_intake_admin(text,jsonb),public.ls_booking_clients() to authenticated;

create or replace function ls_private.available(p_service text,p_day date,p_exclude uuid default null) returns table(start_time time) language sql stable set search_path='' as $$
 with cfg as(select * from public.ls_schedule where id and release_ready and (select booking_enabled from public.ls_release_flags where id) and anchor is not null and step is not null and horizon is not null and hold is not null),
 svc as(select * from public.ls_services where id=p_service and duration_minutes is not null),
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
create or replace function public.ls_slots(p_service text,p_day date) returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('start_time',to_char(a.start_time,'HH24:MI')) order by a.start_time),'[]'::jsonb) from ls_private.available(p_service,p_day) a where exists(select 1 from public.ls_services where id=p_service and active)
$$;
create or replace function ls_private.make_booking(p jsonb,p_customer uuid,p_admin boolean) returns jsonb language plpgsql set search_path='' as $$
declare s public.ls_services%rowtype; cfg public.ls_schedule%rowtype; b public.ls_bookings%rowtype; d date; t time; rid uuid; line uuid; bal jsonb; plan public.ls_plans%rowtype;
begin
 perform ls_private.lock_studio();perform ls_private.expire_holds();perform ls_private.require_intake(p_customer);
 rid:=(p->>'request_id')::uuid;d:=(p->>'day')::date;t:=(p->>'start_time')::time;
 select * into b from public.ls_bookings where request_id=rid;
 if found then
  if p_customer is not null and b.customer_id=p_customer and b.service_id=p->>'service_id' and b.day=d and b.start_time=t then return jsonb_build_object('id',b.id,'status',b.status); end if;
  raise exception 'Request conflict';
 end if;
 select * into cfg from public.ls_schedule where id;
 perform ls_private.require_feature('booking');
 if not cfg.release_ready then raise exception 'Schedule not enabled';end if;
 if p_customer is null and not p_admin and not cfg.guest_enabled then raise exception 'Sign in required' using errcode='42501';end if;
 select * into s from public.ls_services where id=p->>'service_id' and (active or (p_admin and nullif(p->>'plan_line_id','') is not null)) and duration_minutes is not null;
 if not found or not exists(select 1 from ls_private.available(s.id,d) a where a.start_time=t) then raise exception 'Slot not available' using errcode='23505';end if;
 if p ? 'plan_line_id' and nullif(p->>'plan_line_id','') is not null then
  line:=(p->>'plan_line_id')::uuid;
  select pl.* into plan from public.ls_plans pl join public.ls_plan_lines l on l.plan_id=pl.id where l.id=line and l.service_id=s.id and pl.customer_id=p_customer and pl.claimed and not pl.refunded and pl.valid_until>=d;
  if not found or ls_private.plan_received(plan.id)<plan.agreed_cents then raise exception 'Plan unavailable';end if;
  bal:=ls_private.line_balance(line);if (bal->>'available')::integer<1 then raise exception 'No credits';end if;
 end if;
 insert into public.ls_bookings(customer_id,customer_name,phone,service_id,service_name,price_cents,duration_minutes,day,start_time,end_time,note,status,expires_at,plan_line_id,request_id)
 values(p_customer,p->>'customer_name',p->>'phone',s.id,s.name,s.price_cents,s.duration_minutes,d,t,t+make_interval(mins=>s.duration_minutes),coalesce(p->>'note',''),case when p_admin then 'confirmed' when coalesce((p->>'hold_only')::boolean,false) then 'held' else 'pending' end,case when not p_admin and coalesce((p->>'hold_only')::boolean,false) then now()+make_interval(mins=>cfg.hold) else null end,line,rid) returning * into b;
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
 if not exists(select 1 from public.ls_services where id=b.service_id and active and duration_minutes=b.duration_minutes and price_cents=b.price_cents) then raise exception 'Service changed; select another slot';end if;
 if nullif(p_payload->>'look_id','') is not null and not exists(select 1 from public.ls_portfolio where id=(p_payload->>'look_id')::uuid and status='published') then raise exception 'Look unavailable';end if;
 if nullif(p_payload->>'inspiration_id','') is not null and not exists(select 1 from public.ls_inspiration where id=(p_payload->>'inspiration_id')::uuid and customer_id=c and removed_at is null) then raise exception 'Inspiration unavailable';end if;
 update public.ls_bookings set status='pending',expires_at=null,customer_name=p_payload->>'customer_name',phone=p_payload->>'phone',note=coalesce(p_payload->>'note',''),look_id=nullif(p_payload->>'look_id','')::uuid,inspiration_id=nullif(p_payload->>'inspiration_id','')::uuid where id=b.id;
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'confirm_hold',b.id);
 return jsonb_build_object('id',b.id,'status','pending');
end$$;
create or replace function public.ls_account_action(p_action text,p_payload jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare c uuid;b public.ls_bookings%rowtype;p public.ls_plans%rowtype;code public.ls_codes%rowtype;d date;t time;pid uuid;
begin
 c:=ls_private.customer();perform ls_private.lock_studio();perform ls_private.expire_holds();
 if p_action in('claim') then perform ls_private.require_feature('commercial');end if;
 if p_action in('reschedule','waitlist') then perform ls_private.require_feature('booking');perform ls_private.require_intake(c);end if;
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
   if not exists(select 1 from public.ls_services where id=b.service_id and duration_minutes=b.duration_minutes) then raise exception 'Duration changed; administrative review required';end if;
   if p_payload->>'service_id' is distinct from b.service_id or not exists(select 1 from ls_private.available(b.service_id,d,b.id) a where a.start_time=t) then raise exception 'Slot unavailable';end if;
   if b.plan_line_id is not null and not exists(select 1 from public.ls_plan_lines l join public.ls_plans pl on pl.id=l.plan_id where l.id=b.plan_line_id and pl.valid_until>=d and not pl.refunded) then raise exception 'Plan expired';end if;
   if t+make_interval(mins=>b.duration_minutes)<=t then raise exception 'Invalid duration';end if;
   update public.ls_bookings set day=d,start_time=t,end_time=t+make_interval(mins=>b.duration_minutes) where id=b.id;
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
create or replace function public.ls_admin_action(p_action text,p_payload jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare x jsonb:=p_payload; v_id uuid; rid uuid; c uuid; b public.ls_bookings%rowtype; p public.ls_plans%rowtype; s public.ls_services%rowtype; line jsonb; q integer; u integer; cat bigint:=0; sub bigint:=0; disc bigint; agreed bigint; amount bigint; already bigint; cash public.ls_cash%rowtype; code text; d date; t time; e time; kind text; expected bigint;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 if p_action in('manual_booking','booking_status','exception','remove_exception','schedule','duration','close_waitlist') then perform ls_private.require_feature('booking');end if;
 if p_action in('create_plan','plan_receipt','booking_receipt','refund_plan','issue_code','cash_open','cash_close','expense') then perform ls_private.require_feature('commercial');end if;
 if p_action in('content','portfolio_draft','portfolio_edit','portfolio_publish','portfolio_archive','portfolio_restore') then perform ls_private.require_feature('media');end if;
 if p_action in('material','stock_adjust') then perform ls_private.require_feature('stock');end if;
 perform ls_private.lock_studio();perform ls_private.expire_holds();
 case p_action
 when 'customer' then
 insert into public.ls_customers(full_name,phone,preferences) values(x->>'full_name',x->>'phone',coalesce(x->>'preferences','')) returning id into v_id;
 when 'manual_booking' then
 c:=(x->>'customer_id')::uuid;perform ls_private.require_intake(c);select full_name,phone into kind,code from public.ls_customers where id=c;return ls_private.make_booking(x||jsonb_build_object('customer_name',kind,'phone',code),c,true);
 when 'booking_status' then
 select * into b from public.ls_bookings where id=(x->>'id')::uuid for update;
 if not found then raise exception 'Booking not found';end if;
 kind:=x->>'status';
 if kind='confirmed' and b.customer_id is not null and b.created_at>=timestamptz '2026-12-12 00:00:00-03' then perform ls_private.require_intake(b.customer_id);end if;
 if b.status=kind then return jsonb_build_object('ok',true);end if;
 if not ((b.status='pending' and kind in('confirmed','cancelled')) or (b.status='confirmed' and kind in('completed','cancelled'))) then raise exception 'Invalid transition';end if;
 update public.ls_bookings set status=kind,expires_at=null where id=b.id;v_id:=b.id;
 if b.plan_line_id is not null and kind in('completed','cancelled') then insert into public.ls_credit_events(line_id,booking_id,kind) values(b.plan_line_id,b.id,case when kind='completed' then 'consume' else 'release' end);end if;
 when 'exception' then
 d:=(x->>'day')::date;kind:=x->>'kind';t:=(x->>'start_time')::time;e:=(x->>'end_time')::time;
 if kind='closed' then t:=time '00:00';e:=time '24:00';end if;
 if kind in('closed','block') and exists(select 1 from public.ls_bookings where day=d and status in('held','pending','confirmed') and start_time<e and t<end_time) then raise exception 'Conflicting booking';end if;
 insert into public.ls_exceptions(day,kind,start_time,end_time,reason) values(d,kind,t,e,coalesce(x->>'reason','')) returning id into v_id;
 when 'remove_exception' then
 v_id:=(x->>'id')::uuid;
 if exists(select 1 from public.ls_exceptions a join public.ls_bookings b on a.day=b.day where a.id=v_id and a.kind='open' and b.status in('held','pending','confirmed') and b.start_time<a.end_time and a.start_time<b.end_time) then raise exception 'Conflicting booking';end if;
 delete from public.ls_exceptions where id=v_id;
 when 'schedule' then
 if x->>'verified' is distinct from 'on' then raise exception 'Confirmation required';end if;
 if exists(select 1 from public.ls_bookings where day>=ls_private.local_day() and status in('held','pending','confirmed')) then raise exception 'Reconcile existing bookings before changing schedule';end if;
 update public.ls_schedule set anchor=(x->>'anchor')::date,start_time=(x->>'start_time')::time,end_time=(x->>'end_time')::time,step=(x->>'step')::integer,horizon=(x->>'horizon')::integer,hold=(x->>'hold')::integer where id;
 when 'duration' then update public.ls_services set duration_minutes=(x->>'duration')::integer where id=x->>'service_id';
 when 'create_plan' then
 rid:=(x->>'request_id')::uuid;select * into p from public.ls_plans where request_id=rid;if found then return jsonb_build_object('ok',true,'id',p.id);end if;
 if jsonb_typeof(x->'lines')<>'array' or jsonb_array_length(x->'lines') not between 1 and 100 then raise exception 'Invalid lines';end if;
 for line in select value from jsonb_array_elements(x->'lines') loop
 select * into s from public.ls_services where id=line->>'serviceId' and active;
 if not found then raise exception 'Invalid service';end if;
 q:=(line->>'quantity')::integer;u:=(line->>'unit')::integer;
 if q not between 1 and 1000 or u not between 1 and s.price_cents or (line->>'catalogUnit')::integer<>s.price_cents then raise exception 'Invalid or stale quote';end if;
 cat:=cat+q::bigint*s.price_cents;sub:=sub+q::bigint*u;
 end loop;
 disc:=(x->>'package_discount')::bigint;agreed:=sub-disc;
 if disc<0 or agreed<=0 or agreed<>(x->>'expected_total')::bigint or (x->>'valid_until')::date<ls_private.local_day() then raise exception 'Invalid quote';end if;
 insert into public.ls_plans(customer_id,title,terms,valid_until,catalog_cents,package_discount,agreed_cents,request_id) values((x->>'customer_id')::uuid,x->>'title',coalesce(x->>'terms',''),(x->>'valid_until')::date,cat,disc,agreed,rid) returning id into v_id;
 for line in select value from jsonb_array_elements(x->'lines') loop
 select * into s from public.ls_services where id=line->>'serviceId';
 insert into public.ls_plan_lines(plan_id,service_id,service_name,quantity,catalog_unit,agreed_unit) values(v_id,s.id,s.name,(line->>'quantity')::integer,s.price_cents,(line->>'unit')::integer);
 end loop;
 when 'plan_receipt','booking_receipt' then
 rid:=(x->>'request_id')::uuid;amount:=(x->>'amount_cents')::bigint;kind:=x->>'method';
 if exists(select 1 from public.ls_receipts where request_id=rid) then return jsonb_build_object('ok',true);end if;
 if amount<=0 or kind not in('cash','pix','card') then raise exception 'Invalid receipt';end if;
 select * into cash from public.ls_cash where status='open';if kind='cash' and not found then raise exception 'Open cash first';end if;
 if p_action='plan_receipt' then
 select * into p from public.ls_plans where id=(x->>'plan_id')::uuid and not refunded for update;
 if not found or ls_private.plan_received(p.id)+amount>p.agreed_cents then raise exception 'Invalid balance';end if;
 insert into public.ls_receipts(plan_id,amount_cents,method,cash_id,request_id) values(p.id,amount,kind,cash.id,rid) returning id into v_id;
 else
 select * into b from public.ls_bookings where id=(x->>'booking_id')::uuid and status='completed' and plan_line_id is null for update;
 if not found then raise exception 'Invalid booking';end if;
 agreed:=(x->>'agreed_cents')::bigint;select coalesce(sum(amount_cents),0) into already from public.ls_receipts where booking_id=b.id;
 if agreed not between 1 and b.price_cents or already+amount>agreed then raise exception 'Invalid balance';end if;
 if b.negotiated_cents is not null and agreed<>b.negotiated_cents then raise exception 'Negotiated amount cannot be silently changed';end if;
 if b.negotiated_cents is null then update public.ls_bookings set negotiated_cents=agreed where id=b.id;end if;
 insert into public.ls_receipts(booking_id,amount_cents,method,cash_id,request_id) values(b.id,amount,kind,cash.id,rid) returning id into v_id;
 end if;
 when 'refund_plan' then
 rid:=(x->>'request_id')::uuid;
 if exists(select 1 from public.ls_refunds where request_id=rid) then return jsonb_build_object('ok',true);end if;
 select * into p from public.ls_plans where id=(x->>'plan_id')::uuid and not refunded for update;
 if not found or ls_private.plan_received(p.id)<>p.agreed_cents then raise exception 'Only fully paid unused plans may be refunded';end if;
 if exists(select 1 from public.ls_plan_lines l join public.ls_bookings b on b.plan_line_id=l.id where l.plan_id=p.id and b.status in('held','pending','confirmed','completed')) then raise exception 'Plan has reserved or used credits';end if;
 select * into cash from public.ls_cash where status='open';if x->>'method'='cash' and not found then raise exception 'Open cash first';end if;
 insert into public.ls_refunds(plan_id,amount_cents,method,cash_id,reason,request_id) values(p.id,p.agreed_cents,x->>'method',cash.id,x->>'reason',rid) returning id into v_id;
 update public.ls_plans set refunded=true where id=p.id;
 update public.ls_codes set revoked_at=now() where plan_id=p.id and used_at is null and revoked_at is null;
 when 'close_waitlist' then
 v_id:=(x->>'id')::uuid;update public.ls_waitlist set status='closed' where id=v_id;
 when 'issue_code' then
 select * into p from public.ls_plans where id=(x->>'plan_id')::uuid and not claimed and not refunded and valid_until>=ls_private.local_day() for update;
 if not found or ls_private.plan_received(p.id)<>p.agreed_cents or not exists(select 1 from public.ls_customers where id=p.customer_id and user_id is not null) then raise exception 'Paid verified customer required';end if;
 update public.ls_codes set revoked_at=now() where plan_id=p.id and used_at is null and revoked_at is null;
 code:=encode(extensions.gen_random_bytes(16),'hex');
 insert into public.ls_codes(plan_id,digest) values(p.id,extensions.digest(code,'sha256'));
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'issue_code',p.id);
 return jsonb_build_object('ok',true,'code',code);
 when 'cash_open' then insert into public.ls_cash(status,opening_cents) values('open',(x->>'opening_cents')::bigint) returning id into v_id;
 when 'cash_close' then
 select * into cash from public.ls_cash where status='open' for update;if not found then raise exception 'Cash not open';end if;
 expected:=cash.opening_cents+(select coalesce(sum(amount_cents),0) from public.ls_receipts where cash_id=cash.id and method='cash')-(select coalesce(sum(amount_cents),0) from public.ls_expenses where cash_id=cash.id and method='cash')-(select coalesce(sum(amount_cents),0) from public.ls_refunds where cash_id=cash.id and method='cash');
 amount:=(x->>'counted_cents')::bigint;if amount<>expected and nullif(trim(x->>'reason'),'') is null then raise exception 'Justification required';end if;
 update public.ls_cash set status='closed',counted_cents=amount,expected_cents=expected,reason=x->>'reason',closed_at=now() where id=cash.id;v_id:=cash.id;
 when 'expense' then
 rid:=(x->>'request_id')::uuid;select * into cash from public.ls_cash where status='open';if x->>'method'='cash' and not found then raise exception 'Open cash first';end if;
 insert into public.ls_expenses(description,amount_cents,method,cash_id,request_id) values(x->>'description',(x->>'amount_cents')::bigint,x->>'method',cash.id,rid) on conflict(request_id) do nothing returning id into v_id;
 when 'content' then
 insert into public.ls_site_revisions(payload,actor) select to_jsonb(s),auth.uid() from public.ls_site s where id;
 update public.ls_site set about=coalesce(x->>'about',''),faq=coalesce(x->>'faq',''),contact=coalesce(x->>'contact','') where id;
 when 'portfolio_draft' then raise exception 'Use validated private media upload';
 when 'portfolio_edit' then
 v_id:=(x->>'id')::uuid;
 if nullif(trim(x->>'title'),'') is null or nullif(trim(x->>'alt'),'') is null or (x->>'sort_order')::integer<0 then raise exception 'Invalid portfolio metadata';end if;
 select to_jsonb(pf) into line from public.ls_portfolio pf where pf.id=v_id for update;
 if not found then raise exception 'Look not found';end if;
 if nullif(x->>'service_id','') is not null and not exists(select 1 from public.ls_services where id=x->>'service_id' and active) then raise exception 'Service not available';end if;
 if line->>'status'='published' then
 insert into public.ls_portfolio_pending(look_id,payload,actor)
 values(v_id,jsonb_build_object('title',x->>'title','alt',x->>'alt','caption',coalesce(x->>'caption',''),'category',coalesce(x->>'category',''),'service_id',nullif(x->>'service_id',''),'sort_order',(x->>'sort_order')::integer),auth.uid())
 on conflict(look_id) do update set payload=public.ls_portfolio_pending.payload||excluded.payload,actor=excluded.actor,updated_at=now();
 else
 insert into public.ls_portfolio_revisions(look_id,payload,actor) values(v_id,line,auth.uid());
 update public.ls_portfolio set title=x->>'title',alt=x->>'alt',caption=coalesce(x->>'caption',''),category=coalesce(x->>'category',''),service_id=nullif(x->>'service_id',''),sort_order=(x->>'sort_order')::integer where id=v_id;
 end if;
 when 'portfolio_publish' then
 v_id:=(x->>'id')::uuid;
 select to_jsonb(pf) into line from public.ls_portfolio pf where pf.id=v_id for update;
 if not found then raise exception 'Look not found';end if;
 line:=line||coalesce((select payload from public.ls_portfolio_pending where look_id=v_id),'{}'::jsonb);
 if not exists(select 1 from public.ls_media m where m.id=(line->>'media_id')::uuid and m.kind='portfolio' and m.consent_at is not null) then raise exception 'Validated consented media required';end if;
 if nullif(trim(line->>'title'),'') is null or nullif(trim(line->>'alt'),'') is null then raise exception 'Missing required metadata';end if;
 insert into public.ls_portfolio_revisions(look_id,payload,actor) select pf.id,to_jsonb(pf),auth.uid() from public.ls_portfolio pf where pf.id=v_id;
 update public.ls_portfolio set title=line->>'title',alt=line->>'alt',caption=coalesce(line->>'caption',''),category=coalesce(line->>'category',''),media_id=(line->>'media_id')::uuid,image_url=line->>'image_url',service_id=line->>'service_id',sort_order=(line->>'sort_order')::integer,status='published' where id=v_id;
 delete from public.ls_portfolio_pending where look_id=v_id;
 when 'portfolio_archive' then
 v_id:=(x->>'id')::uuid;
 insert into public.ls_portfolio_revisions(look_id,payload,actor) select pf.id,to_jsonb(pf),auth.uid() from public.ls_portfolio pf where pf.id=v_id;
 update public.ls_portfolio set status='archived' where id=v_id;
 when 'portfolio_restore' then
 v_id:=(x->>'id')::uuid;
 select payload into line from public.ls_portfolio_revisions where look_id=v_id order by id desc limit 1;
 if not found then raise exception 'Revision not found';end if;
 -- A restore is a draft; never disrupt the currently published revision.
 insert into public.ls_portfolio_pending(look_id,payload,actor)
 values(v_id,line-'id'-'status'-'created_at',auth.uid())
 on conflict(look_id) do update set payload=excluded.payload,actor=excluded.actor,updated_at=now();
 when 'material' then insert into public.ls_materials(name,unit,minimum) values(x->>'name',x->>'unit',(x->>'minimum')::numeric) returning id into v_id;
 when 'stock_adjust' then
 v_id:=(x->>'id')::uuid;update public.ls_materials set quantity=quantity+(x->>'delta')::numeric where id=v_id;
 if not found then raise exception 'Material not found';end if;
 insert into public.ls_stock_events(material_id,delta,reason,actor) values(v_id,(x->>'delta')::numeric,x->>'reason',auth.uid());
 else raise exception 'Unknown action';end case;
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'admin_'||p_action,v_id);
 return jsonb_build_object('ok',true,'id',v_id);
end$$;
notify pgrst,'reload schema';
commit;
