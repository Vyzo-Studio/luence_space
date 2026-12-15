begin;
CREATE OR REPLACE FUNCTION public.ls_admin_action(p_action text, p_payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
 if kind in('confirmed','completed') and b.customer_id is not null and b.intake_reconfirmed_at is not null then perform ls_private.require_intake(b.customer_id);end if;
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
 if exists(select 1 from public.ls_exceptions a join public.ls_bookings bk on a.day=bk.day where a.id=v_id and a.kind='open' and bk.status in('held','pending','confirmed') and bk.start_time<a.end_time and a.start_time<bk.end_time) then raise exception 'Conflicting booking';end if;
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
end$function$
;
commit;
