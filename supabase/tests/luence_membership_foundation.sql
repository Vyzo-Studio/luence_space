begin;
-- Execute após aplicar a migração em ambiente isolado.

do $test$
declare adminid uuid:=gen_random_uuid(); clientid uuid:=gen_random_uuid(); otherid uuid:=gen_random_uuid(); cid uuid; plan uuid; contract uuid; movement uuid; payid uuid:=gen_random_uuid(); ref uuid:=gen_random_uuid(); svc text; svc2 text; j jsonb; blocked boolean;
begin
 if has_schema_privilege('authenticated','luence_membership_private','usage') then raise exception 'private schema exposed'; end if;
 if has_function_privilege('anon','public.luence_membership_admin_data(integer,text)','execute') then raise exception 'anon admin RPC exposed'; end if;
 insert into auth.users(id,email,email_confirmed_at) values(adminid,adminid||'@luence-test.invalid',now()),(clientid,clientid||'@luence-test.invalid',now()),(otherid,otherid||'@luence-test.invalid',now());
 insert into public.luence_admin_users(user_id) values(adminid);
 perform set_config('request.jwt.claim.sub',clientid::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',clientid,'role','authenticated')::text,true);
 cid:=public.luence_membership_register_profile('Cliente QA','61999999999');
 if public.luence_is_admin() or public.is_admin() then raise exception 'privilege escalation'; end if;
 blocked:=false; begin perform public.luence_membership_admin_data(); exception when insufficient_privilege then blocked:=true; end; if not blocked then raise exception 'client accessed admin'; end if;
 blocked:=false; begin perform public.haus_combo_admin_summary(); exception when others then blocked:=true; end; if not blocked then raise exception 'client accessed HAUS'; end if;
 perform set_config('request.jwt.claim.sub',adminid::text,true); perform set_config('request.jwt.claims',jsonb_build_object('sub',adminid,'role','authenticated')::text,true);
 select id into svc from public.luence_services where active order by id limit 1; select id into svc2 from public.luence_services where active and id<>svc order by id limit 1;
 plan:=public.luence_membership_admin_save_plan(null,'QA plano','Teste isolado',16000,30,jsonb_build_array(jsonb_build_object('service_id',svc,'quantity',4),jsonb_build_object('service_id',svc2,'quantity',2)),false,true);
 contract:=public.luence_membership_admin_assign(ref,cid,plan,timezone('America/Sao_Paulo',now())::date);
 if public.luence_membership_admin_assign(ref,cid,plan,timezone('America/Sao_Paulo',now())::date)<>contract then raise exception 'assignment not idempotent'; end if;
 perform public.luence_membership_admin_pay(payid,contract,10000,'pix',timezone('America/Sao_Paulo',now())::date);
 perform public.luence_membership_admin_pay(payid,contract,10000,'pix',timezone('America/Sao_Paulo',now())::date);
 if luence_membership_private.balance(contract,svc)<>0 then raise exception 'early grant'; end if;
 perform public.luence_membership_admin_pay(gen_random_uuid(),contract,6000,'cash',timezone('America/Sao_Paulo',now())::date);
 if luence_membership_private.balance(contract,svc)<>4 or luence_membership_private.balance(contract,svc2)<>2 then raise exception 'quota mismatch'; end if;
 ref:=gen_random_uuid(); movement:=public.luence_membership_admin_redeem(ref,contract,svc,'QA utilização');
 perform public.luence_membership_admin_redeem(ref,contract,svc,'QA utilização');
 if luence_membership_private.balance(contract,svc)<>3 then raise exception 'duplicate redemption'; end if;
 perform public.luence_membership_admin_reverse(gen_random_uuid(),movement,'QA correção');
 blocked:=false; begin perform public.luence_membership_admin_reverse(gen_random_uuid(),movement,'QA correção'); exception when others then blocked:=true; end;
 if not blocked or luence_membership_private.balance(contract,svc)<>4 then raise exception 'duplicate reversal'; end if;
 perform public.luence_membership_admin_save_plan(plan,'QA plano alterado','',18000,30,jsonb_build_array(jsonb_build_object('service_id',svc,'quantity',8)),false,true);
 if (select price_cents from luence_membership_private.contracts where id=contract)<>16000 or (select quantity from luence_membership_private.contract_services where contract_id=contract and service_id=svc)<>4 then raise exception 'snapshot altered'; end if;
 perform set_config('request.jwt.claim.sub',otherid::text,true); perform set_config('request.jwt.claims',jsonb_build_object('sub',otherid,'role','authenticated')::text,true);
 perform public.luence_membership_register_profile('Outro QA','61999999999');
 j:=public.luence_membership_me();
 if jsonb_array_length(j->'contracts')<>0 then raise exception 'customer leak'; end if;
 perform set_config('request.jwt.claim.sub',clientid::text,true); perform set_config('request.jwt.claims',jsonb_build_object('sub',clientid,'role','authenticated')::text,true);
 j:=public.luence_membership_me(); if jsonb_array_length(j->'contracts')<>1 or jsonb_array_length(j->'payments')<>2 then raise exception 'customer data mismatch'; end if;
end $test$;
select 'membership foundation transaction checks passed; rollback follows' as result;
rollback;