begin;
do $test$
declare a uuid:=gen_random_uuid();b uuid:=gen_random_uuid();
begin
 insert into auth.users(id,email,email_confirmed_at) values(a,a||'@luence-cxqa.invalid',now()),(b,b||'@luence-cxqa.invalid',now());
 perform set_config('luence.qa_a',a::text,true);perform set_config('luence.qa_b',b::text,true);
end;$test$;
set local role authenticated;
do $test$
declare a uuid:=current_setting('luence.qa_a')::uuid;b uuid:=current_setting('luence.qa_b')::uuid;cid uuid;blocked boolean;
begin
 perform set_config('request.jwt.claim.sub',a::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
 cid:=public.luence_membership_register_profile('QA cliente A','61999999999');
 if (public.luence_membership_me()->'profile'->>'id')::uuid<>cid then raise exception 'profile wrong';end if;
 blocked:=false;begin perform public.luence_membership_admin_change_requests();exception when insufficient_privilege then blocked:=true;end;if not blocked then raise exception 'customer admin list access';end if;
 blocked:=false;begin perform public.luence_membership_admin_decide_change(gen_random_uuid(),true,'QA test');exception when insufficient_privilege then blocked:=true;end;if not blocked then raise exception 'customer decides';end if;
 blocked:=false;begin perform count(*) from luence_membership_private.change_requests;exception when insufficient_privilege then blocked:=true;end;if not blocked then raise exception 'private table visible';end if;
 perform set_config('request.jwt.claim.sub',b::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',b,'role','authenticated')::text,true);
 if public.luence_membership_me()->'profile'<>'null'::jsonb then raise exception 'B sees A';end if;
 if public.luence_membership_register_profile('QA cliente B','61999999999')=cid then raise exception 'shared phone merged';end if;
end;$test$;
reset role;
set local role anon;
do $test$
declare blocked boolean;
begin
 perform public.luence_membership_public_plans();
 blocked:=false;begin perform public.luence_membership_me();exception when insufficient_privilege then blocked:=true;end;if not blocked then raise exception 'anon private me';end if;
 blocked:=false;begin perform public.luence_membership_change_request(gen_random_uuid(),gen_random_uuid(),'cancel');exception when insufficient_privilege then blocked:=true;end;if not blocked then raise exception 'anon change access';end if;
end;$test$;
reset role;
select 'actual PostgreSQL anon/authenticated role checks passed' as result;
rollback;