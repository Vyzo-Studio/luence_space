begin;
do $test$
declare a uuid:=gen_random_uuid();u uuid:=gen_random_uuid();cid uuid;offline uuid;j jsonb;blocked boolean;
begin
 insert into auth.users(id,email,email_confirmed_at) values(a,a||'@luence-cxqa.invalid',now()),(u,u||'@luence-cxqa.invalid',now());
 insert into public.luence_admin_users(user_id) values(a);
 perform set_config('request.jwt.claim.sub',u::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 cid:=public.luence_membership_register_profile('Cliente QA CRM','61999999999');
 blocked:=false;begin perform public.luence_membership_admin_data();exception when insufficient_privilege then blocked:=true;end;if not blocked then raise exception 'CRM leaked to customer';end if;
 perform set_config('request.jwt.claim.sub',a::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
 offline:=public.luence_membership_admin_create_customer(gen_random_uuid(),'Offline QA CRM','61999999999');
 j:=public.luence_membership_admin_data(1,'+55 (61) 99999-9999');
 if not exists(select 1 from jsonb_array_elements(j->'customers') x where x->>'id'=cid::text and (x->>'account_linked')::boolean and (x->>'account_verified')::boolean) or not exists(select 1 from jsonb_array_elements(j->'customers') x where x->>'id'=offline::text and not (x->>'account_linked')::boolean) then raise exception 'CRM verification/search failed';end if;
end;$test$;
select 'CRM privacy and normalized search checks passed' as result;
rollback;