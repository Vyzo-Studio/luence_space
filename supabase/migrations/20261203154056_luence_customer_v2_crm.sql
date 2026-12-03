CREATE OR REPLACE FUNCTION public.luence_membership_admin_data(p_page integer DEFAULT 1, p_search text DEFAULT ''::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare term text:=left(btrim(coalesce(p_search,'')),100); pg integer:=greatest(1,least(coalesce(p_page,1),10000)); digits text:=regexp_replace(coalesce(p_search,''),'[^0-9]','','g');
begin
 perform luence_membership_private.require_admin();
 return jsonb_build_object('plans',coalesce((select jsonb_agg(luence_membership_private.plan_json(p.id) order by p.created_at desc) from luence_membership_private.plans p),'[]'::jsonb),
 'customers',coalesce((select jsonb_agg(to_jsonb(c) order by c.name) from (select z.id,z.name,z.phone,z.user_id is not null as account_linked,exists(select 1 from auth.users a where a.id=z.user_id and (a.email_confirmed_at is not null or a.phone_confirmed_at is not null)) as account_verified,(select count(*) from luence_membership_private.contracts c where c.customer_id=z.id and c.status='active' and timezone('America/Sao_Paulo',now())::date>=c.start_date and timezone('America/Sao_Paulo',now())::date<c.end_date) as active_contracts,(select jsonb_build_object('date',b.booking_date,'time',b.booking_time,'service',b.service_name) from luence_membership_private.booking_links l join public.luence_bookings b on b.id=l.booking_id where l.customer_id=z.id and b.status='confirmed' and b.booking_date+b.booking_time>timezone('America/Sao_Paulo',now()) order by b.booking_date,b.booking_time limit 1) as next_booking from luence_membership_private.customers z where term='' or z.name ilike '%'||term||'%' or z.phone ilike '%'||term||'%' or (length(digits)>=3 and (z.phone like '%'||digits||'%' or '55'||z.phone like '%'||digits||'%')) order by z.name limit 100) c),'[]'::jsonb),
 'contracts',coalesce((select jsonb_agg(luence_membership_private.contract_json(c.id)||jsonb_build_object('customer_name',c.name) order by c.created_at desc) from (select m.id,m.created_at,u.name from luence_membership_private.contracts m join luence_membership_private.customers u on u.id=m.customer_id where term='' or u.name ilike '%'||term||'%' or u.phone ilike '%'||term||'%' or (length(digits)>=3 and (u.phone like '%'||digits||'%' or '55'||u.phone like '%'||digits||'%')) or m.plan_name ilike '%'||term||'%' order by m.created_at desc limit 30 offset (pg-1)*30) c),'[]'::jsonb),
 'requests',coalesce((select jsonb_agg(to_jsonb(q) order by q.created_at desc) from (select r.id,r.customer_id,r.plan_id,r.created_at,c.name as customer_name,p.name as plan_name from luence_membership_private.requests r join luence_membership_private.customers c on c.id=r.customer_id join luence_membership_private.plans p on p.id=r.plan_id where r.status='pending' order by r.created_at desc limit 100) q),'[]'::jsonb),
 'received_cents',coalesce((select sum(amount_cents) from luence_membership_private.payments),0));
end; $function$;
CREATE OR REPLACE FUNCTION public.luence_membership_me()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v uuid; k text; d date:=timezone('America/Sao_Paulo',now())::date;
begin
 k:=luence_membership_private.require_verified_identity();
 select id into v from luence_membership_private.customers where user_id=auth.uid();
 if v is not null and k='phone' then perform luence_membership_private.customer_id();end if;
 return jsonb_build_object('server_date',d,'server_now',now(),'identity_kind',k,
 'profile',(select jsonb_build_object('id',c.id,'name',c.name,'phone',c.phone,'phone_verified',exists(select 1 from auth.users a where a.id=auth.uid() and a.phone_confirmed_at is not null and regexp_replace(a.phone,'[^0-9]','','g') in (c.phone,'55'||c.phone))) from luence_membership_private.customers c where c.id=v),
 'contracts',coalesce((select jsonb_agg((luence_membership_private.contract_json(c.id)-'created_by'-'request_id'-'customer_id')||jsonb_build_object('last_eligible_date',c.end_date-1) order by c.created_at desc) from luence_membership_private.contracts c where c.customer_id=v),'[]'::jsonb),
 'payments',coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'contract_id',p.contract_id,'amount_cents',p.amount_cents,'method',p.method,'received_on',p.received_on,'plan_name',c.plan_name) order by p.created_at desc) from luence_membership_private.payments p join luence_membership_private.contracts c on c.id=p.contract_id where c.customer_id=v),'[]'::jsonb),
 'history',coalesce((select jsonb_agg(to_jsonb(h) order by h.created_at desc) from (
 select m.created_at,m.kind as event,c.plan_name,s.service_name,m.quantity,case when m.kind='redeem' and exists(select 1 from luence_membership_private.booking_links l where l.booking_id=m.request_id and l.contract_id=c.id) then m.request_id else null end as booking_id
 from luence_membership_private.movements m join luence_membership_private.contracts c on c.id=m.contract_id join luence_membership_private.contract_services s on s.contract_id=c.id and s.service_id=m.service_id where c.customer_id=v
 union all
 select e.created_at,e.event,c.plan_name,b.service_name,1,e.booking_id from luence_membership_private.booking_events e join luence_membership_private.booking_links l on l.booking_id=e.booking_id join luence_membership_private.contracts c on c.id=l.contract_id join public.luence_bookings b on b.id=l.booking_id where l.customer_id=v and e.event in ('reserve','release')
 order by created_at desc limit 200) h),'[]'::jsonb));
end;$function$;
