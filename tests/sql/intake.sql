\set ON_ERROR_STOP on
begin;
insert into auth.users values('11000000-0000-4000-8000-000000000001',now(),'{}'),('11000000-0000-4000-8000-000000000002',now(),'{}'),('11000000-0000-4000-8000-000000000003',now(),'{}');
insert into public.luence_admin_users values('11000000-0000-4000-8000-000000000001');
update public.ls_release_flags set account_enabled=true,admin_enabled=true,booking_enabled=true where id;
update public.ls_business_settings set confirmed=true where id;
select set_config('request.jwt.claim.sub','11000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"aal":"aal2"}',true);
set local role authenticated;
select public.ls_intake_admin('configure','{"legal_review":true,"terms":"Synthetic QA terms not production text.","privacy_notice":"Synthetic QA privacy not production text."}');
reset role;
select set_config('request.jwt.claim.sub','11000000-0000-4000-8000-000000000002',true);
select set_config('request.jwt.claims','{"aal":"aal1"}',true);
set local role authenticated;
do $$declare r jsonb;v text;begin
 v:=public.ls_intake('read')->>'version';
 r:=public.ls_intake('save',jsonb_build_object('version',v,'first_name','QA','last_name','A','phone','+5561999990002','answer','yes','restrictions','QA material','terms',true,'privacy',true,'risk',true,'adult',true,'health_consent',true));
 if not (r->>'pending_review')::boolean or (r->>'ready')::boolean then raise exception 'Risk bypass';end if;
 begin perform public.ls_intake_admin('read');raise exception 'Unauthorized admin';exception when insufficient_privilege then null;end;
end$$;
reset role;
select set_config('request.jwt.claim.sub','11000000-0000-4000-8000-000000000003',true);
set local role authenticated;
do $$begin if (public.ls_intake('read')->>'pending_review')::boolean then raise exception 'Cross user leak';end if;end$$;
reset role;
do $$begin
 if has_table_privilege('authenticated','ls_private.intake','select') or has_function_privilege('anon','public.ls_intake(text,jsonb)','execute') then raise exception 'Health data grants';end if;
 begin perform ls_private.require_intake((select id from public.ls_customers where user_id='11000000-0000-4000-8000-000000000002'));raise exception 'Pending intake passed';exception when insufficient_privilege then null;end;
end$$;
select set_config('request.jwt.claim.sub','11000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"aal":"aal2"}',true);
set local role authenticated;
select public.ls_intake_admin('review',jsonb_build_object('customer_id',public.ls_intake_admin('read')->'queue'->0->>'customer_id','reviewed',true));
reset role;
select ls_private.require_intake((select id from public.ls_customers where user_id='11000000-0000-4000-8000-000000000002'));
select set_config('request.jwt.claim.sub','11000000-0000-4000-8000-000000000002',true);
set local role authenticated;
select public.ls_intake('withdraw');
reset role;
do $$begin
 begin perform ls_private.require_intake((select id from public.ls_customers where user_id='11000000-0000-4000-8000-000000000002'));raise exception 'Withdrawn consent passed';exception when insufficient_privilege then null;end;
end$$;
rollback;
\echo INTAKE ISOLATION PASS
