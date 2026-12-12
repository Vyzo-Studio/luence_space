begin;
alter table public.ls_bookings add column intake_reconfirmed_at timestamptz;
create function public.ls_calendar_month(p_service text,p_month date) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare c public.ls_schedule%rowtype;first_day date;last_day date;d date;st text;out jsonb:='[]'::jsonb;
begin
 if auth.uid() is null or not exists(select 1 from auth.users where id=auth.uid() and email_confirmed_at is not null) then raise exception 'Verified account required' using errcode='42501';end if;
 select * into c from public.ls_schedule where id;
 if p_month is null or p_month<date_trunc('month',ls_private.local_day())::date or p_month>ls_private.local_day()+90 then return out;end if;
 first_day:=date_trunc('month',p_month)::date;last_day:=(first_day+interval '1 month - 1 day')::date;
 for d in select generate_series(first_day,last_day,interval '1 day')::date loop
 st:=case when d<ls_private.local_day() then 'past'
 when not c.release_ready or c.horizon is null or d>ls_private.local_day()+c.horizon or not exists(select 1 from public.ls_services where id=p_service and active and duration_minutes is not null) then 'unavailable'
 when exists(select 1 from public.ls_exceptions where day=d and kind='closed') or (not ls_private.monthly_day(d,c.anchor) and not exists(select 1 from public.ls_exceptions where day=d and kind='open')) then 'closed'
 when exists(select 1 from ls_private.available(p_service,d)) then 'available' else 'full' end;
 out:=out||jsonb_build_array(jsonb_build_object('day',d,'state',st));
 end loop;return out;
end$$;
revoke all on function public.ls_calendar_month(text,date) from public,anon,authenticated;
grant execute on function public.ls_calendar_month(text,date) to authenticated;

create or replace function ls_private.make_booking(p jsonb,p_customer uuid,p_admin boolean) returns jsonb language plpgsql set search_path='' as $$
declare s public.ls_services%rowtype; cfg public.ls_schedule%rowtype; b public.ls_bookings%rowtype; d date; t time; rid uuid; line uuid; bal jsonb; plan public.ls_plans%rowtype;
begin
 perform ls_private.lock_studio();perform ls_private.expire_holds();perform ls_private.require_intake(p_customer);if p->>'intake_reconfirmed' is distinct from 'true' then raise exception 'Reconfirm intake before booking' using errcode='42501';end if;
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
 insert into public.ls_bookings(customer_id,customer_name,phone,service_id,service_name,price_cents,duration_minutes,day,start_time,end_time,note,status,expires_at,plan_line_id,request_id,intake_reconfirmed_at)
 values(p_customer,p->>'customer_name',p->>'phone',s.id,s.name,s.price_cents,s.duration_minutes,d,t,t+make_interval(mins=>s.duration_minutes),coalesce(p->>'note',''),case when p_admin then 'confirmed' when coalesce((p->>'hold_only')::boolean,false) then 'held' else 'pending' end,case when not p_admin and coalesce((p->>'hold_only')::boolean,false) then now()+make_interval(mins=>cfg.hold) else null end,line,rid,now()) returning * into b;
 if line is not null then insert into public.ls_credit_events(line_id,booking_id,kind) values(line,b.id,'reserve');end if;
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'booking_create',b.id);
 return jsonb_build_object('ok',true,'id',b.id,'status',b.status,'expires_at',b.expires_at);
end$$;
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
   if not exists(select 1 from public.ls_services where id=b.service_id and duration_minutes=b.duration_minutes) then raise exception 'Duration changed; administrative review required';end if;
   if p_payload->>'service_id' is distinct from b.service_id or not exists(select 1 from ls_private.available(b.service_id,d,b.id) a where a.start_time=t) then raise exception 'Slot unavailable';end if;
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
 select * into b from public.ls_bookings where id=(x->>'booking_id')::uuid and (status='completed' or (status='confirmed' and x->>'verified_payment'='true')) and plan_line_id is null for update;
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
create or replace function public.ls_admin_read(p_section text) returns jsonb language plpgsql security definer set search_path='' as $$
declare d date:=ls_private.local_day();begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 case p_section
 when 'hoje' then return jsonb_build_object('today_count',(select count(*) from public.ls_bookings where day=d and status in('pending','confirmed','completed')),'pending_count',(select count(*) from public.ls_bookings where status='pending'),'customer_count',(select count(*) from public.ls_customers),'received_today',(select coalesce(sum(amount_cents),0) from public.ls_receipts where (created_at at time zone 'America/Sao_Paulo')::date=d),'active_plans',(select count(*) from public.ls_plans p where claimed and not refunded and valid_until>=d and ls_private.plan_received(p.id)=agreed_cents),'low_stock',(select count(*) from public.ls_materials where quantity<minimum),'bookings',(select coalesce(jsonb_agg(to_jsonb(b) order by day,start_time),'[]') from (select * from public.ls_bookings where day>=d and status in('pending','confirmed') order by day,start_time limit 20)b));
 when 'agenda' then return jsonb_build_object('bookings',(select coalesce(jsonb_agg(to_jsonb(b) order by day,start_time),'[]') from public.ls_bookings b),'exceptions',(select coalesce(jsonb_agg(to_jsonb(e) order by day),'[]') from public.ls_exceptions e),'waitlist',(select coalesce(jsonb_agg(to_jsonb(w)||jsonb_build_object('customer_name',c.full_name,'phone',c.phone,'service_name',s.name) order by w.first_day),'[]') from public.ls_waitlist w join public.ls_customers c on c.id=w.customer_id join public.ls_services s on s.id=w.service_id where w.status='open'));
 when 'clientes' then return jsonb_build_object('customers',(select coalesce(jsonb_agg(to_jsonb(c) order by full_name),'[]') from public.ls_customers c),'bookings',(select coalesce(jsonb_agg(to_jsonb(b)),'[]') from public.ls_bookings b),'plans',(select coalesce(jsonb_agg(to_jsonb(p)),'[]') from public.ls_plans p));
 when 'planos' then return jsonb_build_object('customers',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'full_name',full_name) order by full_name),'[]') from public.ls_customers),'plans',(select coalesce(jsonb_agg(to_jsonb(p)||jsonb_build_object('customer_name',c.full_name,'received_cents',ls_private.plan_received(p.id)) order by p.created_at desc),'[]') from public.ls_plans p join public.ls_customers c on c.id=p.customer_id));
 when 'financeiro' then return jsonb_build_object('received_total',(select coalesce(sum(amount_cents),0) from public.ls_receipts),'refunds_total',(select coalesce(sum(amount_cents),0) from public.ls_refunds),'refunds',(select coalesce(jsonb_agg(to_jsonb(r)),'[]') from public.ls_refunds r),'expenses_total',(select coalesce(sum(amount_cents),0) from public.ls_expenses),'receipts',(select coalesce(jsonb_agg(to_jsonb(r) order by created_at desc),'[]') from public.ls_receipts r),'bookings',(select coalesce(jsonb_agg(to_jsonb(b)),'[]') from public.ls_bookings b where plan_line_id is null and status in('completed','confirmed')),'cash',(select to_jsonb(c) from public.ls_cash c order by opened_at desc limit 1));
 when 'site' then return jsonb_build_object('content',(select to_jsonb(s) from public.ls_site s where id),'portfolio',(select coalesce(jsonb_agg(to_jsonb(pf)||coalesce(pd.payload,'{}'::jsonb)||jsonb_build_object('id',pf.id,'status',pf.status,'has_draft',pd.look_id is not null) order by pf.sort_order),'[]') from public.ls_portfolio pf left join public.ls_portfolio_pending pd on pd.look_id=pf.id));
 when 'configuracoes' then return jsonb_build_object('schedule',(select to_jsonb(s)-'release_ready'-'guest_enabled' from public.ls_schedule s where id));
 when 'materiais' then return jsonb_build_object('materials',(select coalesce(jsonb_agg(to_jsonb(m) order by name),'[]') from public.ls_materials m));
 when 'legado' then return jsonb_build_object('records',(select coalesce(jsonb_agg(jsonb_build_object('source_table',source_table,'source_key',source_key,'record',record,'captured_at',captured_at) order by source_table),'[]') from public.ls_legacy_archive));
 when 'auditoria' then return jsonb_build_object('audit',(select coalesce(jsonb_agg(to_jsonb(a) order by created_at desc),'[]') from (select * from public.ls_audit order by created_at desc limit 100)a));
 else raise exception 'Unknown section';end case;
end$$;
create or replace function public.ls_schedule_control(p_ready boolean) returns jsonb language plpgsql security definer set search_path='' as $$
declare future_count bigint:=0; cfg public.ls_schedule%rowtype;begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('booking');perform ls_private.lock_studio();
 select * into cfg from public.ls_schedule where id for update;
 if p_ready is true then
 if not exists(select 1 from ls_private.intake_policy where id) then raise exception 'Publique os termos e o aviso de privacidade revisados';end if;
 if cfg.anchor is null or cfg.start_time is null or cfg.end_time is null or cfg.step is null or cfg.horizon is null or cfg.hold is null then raise exception 'Complete a configuração da jornada';end if;
 if not exists(select 1 from public.ls_services where active and duration_minutes is not null) then raise exception 'Configure a duração de pelo menos um serviço';end if;
 if to_regclass('public.luence_bookings') is not null then execute 'select count(*) from public.luence_bookings where booking_date >= $1 and status in (''pending'',''confirmed'')' into future_count using ls_private.local_day();if future_count>0 then raise exception 'Reconcilie reservas legadas futuras antes de abrir a agenda';end if;end if;
 if to_regclass('public.luence_blocked_slots') is not null then execute 'select count(*) from public.luence_blocked_slots where booking_date >= $1' into future_count using ls_private.local_day();if future_count>0 then raise exception 'Reconcilie bloqueios legados futuros antes de abrir a agenda';end if;end if;
 end if;
 update public.ls_schedule set release_ready=coalesce(p_ready,false) where id;
 insert into public.ls_audit(actor,action) values(auth.uid(),case when p_ready then 'schedule_open' else 'schedule_close' end);
 return jsonb_build_object('ok',true,'ready',coalesce(p_ready,false));
end$$;
notify pgrst,'reload schema';
commit;
