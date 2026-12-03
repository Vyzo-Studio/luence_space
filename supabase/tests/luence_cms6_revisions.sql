begin;
do $qa$
declare a uuid:=gen_random_uuid(); u uuid:=gen_random_uuid(); d jsonb; v bigint; n bigint; blocked boolean:=false;
begin
 insert into auth.users(id,email,email_confirmed_at) values(a,a||'@luence-cms6qa.invalid',now()),(u,u||'@luence-cms6qa.invalid',now());
 insert into public.luence_admin_users(user_id) values(a);
 perform set_config('request.jwt.claim.sub',u::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 begin perform public.luence_cms6_admin();exception when insufficient_privilege then blocked:=true;end if;
 if not blocked then raise exception 'unauthorized editor';end if;
 perform set_config('request.jwt.claim.sub',a::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
 select draft,version into d,v from luence_membership_private.cms6_state;
 n:=public.luence_cms6_save(v,jsonb_set(d,'{works,0,caption}','"QA nova legenda"'));
 if public.luence_cms6_public()->'works'->0->>'caption'='QA nova legenda' then raise exception 'draft leaked';end if;
 blocked:=false;begin perform public.luence_cms6_save(v,d);exception when others then blocked:=true;end;if not blocked then raise exception 'stale write accepted';end if;
 perform public.luence_cms6_publish(n);
 if public.luence_cms6_public()->'works'->0->>'caption'<>'QA nova legenda' then raise exception 'publish missing';end if;
 n:=public.luence_cms6_save(n,jsonb_set(d,'{works}','[]'));
 perform public.luence_cms6_publish(n);
 if jsonb_array_length(public.luence_cms6_public()->'works')<>0 then raise exception 'empty failed';end if;
 n:=public.luence_cms6_restore(n,v);perform public.luence_cms6_publish(n);
 if jsonb_array_length(public.luence_cms6_public()->'works')<>8 then raise exception 'restore failed';end if;
end;$qa$;
select 'cms6 draft publish restore concurrency checks passed' as result;
rollback;