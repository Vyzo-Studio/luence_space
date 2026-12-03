begin;
do $qa$
declare a uuid:=gen_random_uuid();u uuid:=gen_random_uuid();img uuid;d jsonb;v bigint;n bigint;
begin
 insert into auth.users(id,email,email_confirmed_at) values(a,a||'@luence-color7qa.invalid',now()),(u,u||'@luence-color7qa.invalid',now());
 insert into public.luence_admin_users(user_id) values(a);
 insert into luence_membership_private.color7_assets(jpeg,width,height,actor) values(decode('ffd8ffe0ffd9','hex'),1,1,a) returning id into img;
 perform set_config('request.jwt.claim.sub',a::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
 select draft,version into d,v from luence_membership_private.cms6_state;
 n:=public.luence_cms6_save(v,jsonb_set(d,'{works,0,image}',to_jsonb('asset:'||img::text)));
 perform set_config('request.jwt.claim.sub',u::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 if public.luence_color7_image(img) is not null then raise exception 'portfolio draft leak';end if;
 perform set_config('request.jwt.claim.sub',a::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
 perform public.luence_cms6_publish(n);
 perform set_config('request.jwt.claim.sub',u::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 if public.luence_color7_image(img) is null then raise exception 'portfolio public image missing';end if;
 perform set_config('request.jwt.claim.sub',a::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
 n:=public.luence_cms6_save(n,d);perform public.luence_cms6_publish(n);
 perform set_config('request.jwt.claim.sub',u::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 if public.luence_color7_image(img) is not null then raise exception 'replaced portfolio image still public';end if;
end;$qa$;
select 'shared Luence portfolio image publication passed' as result;
rollback;