\set ON_ERROR_STOP on
begin;
insert into auth.users values
 ('10000000-0000-4000-8000-000000000001',now(),'{"full_name":"QA Admin","phone":"+5561999990001"}'),
 ('10000000-0000-4000-8000-000000000002',now(),'{"full_name":"QA Cliente A","phone":"+5561999990002"}'),
 ('10000000-0000-4000-8000-000000000003',now(),'{"full_name":"QA Cliente B","phone":"+5561999990003"}');
insert into public.luence_admin_users values('10000000-0000-4000-8000-000000000001');
set local role anon;
do $$begin
 if jsonb_array_length(public.ls_catalog())<>4 then raise exception 'Catalog mismatch';end if;
 if has_table_privilege(current_user,'public.ls_customers','select') then raise exception 'Anon direct data access';end if;
 if has_function_privilege(current_user,'public.ls_admin_read(text)','execute') then raise exception 'Anon admin access';end if;
 if jsonb_array_length(public.ls_slots('molde-f1',(now() at time zone 'America/Sao_Paulo')::date+1))<>0 then raise exception 'Unsafe default';end if;
end$$;
reset role;
-- Verify all server gates default closed before opening isolated synthetic fixture.
do $$begin if exists(select 1 from public.ls_release_flags where account_enabled or admin_enabled or booking_enabled or commercial_enabled or media_enabled or stock_enabled) then raise exception 'Unsafe initial release flags';end if;end$$;
update public.ls_release_flags set account_enabled=true,admin_enabled=true,booking_enabled=true,commercial_enabled=true,media_enabled=true,stock_enabled=true where id;
-- Synthetic QA only, never apply these dates/durations to production.
update public.ls_schedule set anchor=ls_private.local_day()+1,start_time='08:00',end_time='18:00',step=30,horizon=30,hold=5,release_ready=true;
update public.ls_services set duration_minutes=60 where id<>'molde-f1';
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',true);
select set_config('request.jwt.claims','{"aal":"aal1"}',true);
set local role authenticated;
select public.ls_account();
do $$begin
 if (public.ls_admin_access()->>'allowed')::boolean then raise exception 'Customer admin access';end if;
 begin perform public.ls_admin_read('clientes');raise exception 'Customer admin access';exception when insufficient_privilege then null;end;
end$$;
reset role;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000003',true);
set local role authenticated;
select public.ls_account();
do $$begin if jsonb_array_length(public.ls_account()->'bookings')<>0 then raise exception 'Customer B leaked';end if;end$$;
reset role;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"aal":"aal2"}',true);
set local role authenticated;
do $$declare c uuid;p uuid;r jsonb; begin
 if not (public.ls_admin_access()->>'allowed')::boolean then raise exception 'Admin denied';end if;
 c:=(public.ls_admin_read('clientes')->'customers'->0->>'id')::uuid;
 r:=public.ls_admin_action('create_plan',jsonb_build_object('customer_id',c,'title','QA 260','terms','QA','valid_until',(now() at time zone 'America/Sao_Paulo')::date+30,'request_id','20000000-0000-4000-8000-000000000001','package_discount',1000,'expected_total',26000,'lines',jsonb_build_array(jsonb_build_object('serviceId','alongamento','quantity',2,'catalogUnit',8500,'unit',7000),jsonb_build_object('serviceId','banho-de-gel','quantity',2,'catalogUnit',7500,'unit',6500))));
 p:=(r->>'id')::uuid;
 perform public.ls_admin_action('plan_receipt',jsonb_build_object('plan_id',p,'amount_cents',10000,'method','pix','request_id','20000000-0000-4000-8000-000000000002'));
 begin perform public.ls_admin_action('issue_code',jsonb_build_object('plan_id',p));raise exception 'Premature issue allowed';exception when raise_exception then if sqlerrm='Premature issue allowed' then raise;end if;end;
 perform public.ls_admin_action('plan_receipt',jsonb_build_object('plan_id',p,'amount_cents',16000,'method','card','request_id','20000000-0000-4000-8000-000000000003'));
 r:=public.ls_admin_action('issue_code',jsonb_build_object('plan_id',p));
 if length(r->>'code')<>32 then raise exception 'No claim code';end if;
 -- Code remains in transaction-local memory, not logs.
 perform set_config('qa.code',r->>'code',true);
end$$;
reset role;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',true);
select set_config('request.jwt.claims','{"aal":"aal1"}',true);
set local role authenticated;
do $$declare r jsonb;b uuid;line_id uuid;dd date:=(now() at time zone 'America/Sao_Paulo')::date+1;begin
 r:=public.ls_account();
 if jsonb_array_length(r->'plans')<>1 then raise exception 'Expected owned plan';end if;
 perform public.ls_account_action('claim',jsonb_build_object('code',current_setting('qa.code')));
 r:=public.ls_account();line_id:=(r->'plans'->0->'lines'->0->>'id')::uuid;
 if (r->'plans'->0->>'agreed_cents')::integer<>26000 then raise exception 'Quote mismatch';end if;
 r:=public.ls_book(jsonb_build_object('service_id','alongamento','day',dd,'start_time','08:00','customer_name','QA Cliente A','phone','+5561999990002','plan_line_id',line_id,'request_id','20000000-0000-4000-8000-000000000004'));
 b:=(r->>'id')::uuid;
 if b is null then raise exception 'Booking not created';end if;
 if exists(select 1 from jsonb_array_elements(public.ls_slots('alongamento',dd)) a where a->>'start_time'='08:00') then raise exception 'Overlap allowed';end if;
 perform public.ls_account_action('cancel',jsonb_build_object('booking_id',b));
end$$;
reset role;
rollback;
\echo SQL acceptance subset passed (fixture auth, not real provider)
