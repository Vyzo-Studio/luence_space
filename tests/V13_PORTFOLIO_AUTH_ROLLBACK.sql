-- Isolated staging only. Apply the paired V13 candidate before running.
begin;
do $qa$
declare a uuid:=gen_random_uuid(); b uuid:=gen_random_uuid();
begin
 insert into auth.users(id,email,email_confirmed_at) values(a,a||'@qa-v13.invalid',now()),(b,b||'@qa-v13.invalid',now());
 insert into public.luence_admin_users(user_id) values(a);
 perform set_config('luence.qa_v13_admin',a::text,true);
 perform set_config('luence.qa_v13_customer',b::text,true);
end;$qa$;
set local role authenticated;
do $qa$
begin
 perform set_config('request.jwt.claim.sub',current_setting('luence.qa_v13_customer'),true);
 if public.luence_portfolio_upload_allowed() is distinct from false then raise exception 'Customer upload authorization failed';end if;
 perform set_config('request.jwt.claim.sub',current_setting('luence.qa_v13_admin'),true);
 if public.luence_portfolio_upload_allowed() is distinct from true then raise exception 'Admin upload authorization failed';end if;
end;$qa$;
reset role;
set local role anon;
do $qa$
declare rejected boolean:=false;
begin
 perform set_config('request.jwt.claim.sub','',true);
 begin perform public.luence_portfolio_upload_allowed();exception when insufficient_privilege then rejected:=true;end;
 if not rejected then raise exception 'Anonymous authorization RPC accessible';end if;
end;$qa$;
reset role;
select 'V13 portfolio authorization role checks passed' as result;
rollback;
