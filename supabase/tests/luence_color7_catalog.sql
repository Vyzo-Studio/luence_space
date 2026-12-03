begin;
do $qa$
declare a uuid:=gen_random_uuid();u uuid:=gen_random_uuid();id uuid:=gen_random_uuid();img uuid;img2 uuid;d jsonb;v bigint;blocked boolean:=false;
begin
 insert into auth.users(id,email,email_confirmed_at) values(a,a||'@luence-color7qa.invalid',now()),(u,u||'@luence-color7qa.invalid',now());
 insert into public.luence_admin_users(user_id) values(a);
 perform set_config('request.jwt.claim.sub',a::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
 d:='{"title":"QA","brand":"QA","family":"Rosa","finish":"Brilho","effect":"","collection":"QA fixture","description":"","pairings":"","bottle":"","nail":"","order":1,"visible":true,"archived":false,"featured":false,"looks":["rosa-classico"]}'::jsonb;
 v:=public.luence_color7_save(id,0,d);
 begin perform public.luence_color7_publish(id,v);exception when others then blocked:=true;end;
 if not blocked then raise exception 'missing photos accepted';end if;
 if exists(select 1 from jsonb_array_elements(public.luence_color7_public()) x where x->>'id'=id::text) then raise exception 'draft leak';end if;
 -- SQL fixture checks authorization and visibility only; it is not a valid decoded image.
 insert into luence_membership_private.color7_assets(jpeg,width,height,actor) values(decode('ffd8ffe0ffd9','hex'),1,1,a) returning color7_assets.id into img;
 insert into luence_membership_private.color7_assets(jpeg,width,height,actor) values(decode('ffd8ffe1ffd9','hex'),1,1,a) returning color7_assets.id into img2;
 d:=jsonb_set(jsonb_set(d,'{bottle}',to_jsonb(img::text)),'{nail}',to_jsonb(img2::text));v:=public.luence_color7_save(id,v,d);
 perform set_config('request.jwt.claim.sub',u::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 if public.luence_color7_image(img) is not null then raise exception 'draft image leak';end if;
 blocked:=false;begin perform public.luence_color7_save(id,v,d);exception when insufficient_privilege then blocked:=true;end;if not blocked then raise exception 'nonadmin write';end if;
 perform set_config('request.jwt.claim.sub',a::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
 perform public.luence_color9_confirm(id,v,'QA-001','QA identidade fixture','QA direitos fixture');
 perform public.luence_color7_publish(id,v);
 if not exists(select 1 from jsonb_array_elements(public.luence_color7_public()) x where x->>'id'=id::text) then raise exception 'published color missing';end if;
 v:=public.luence_color7_save(id,v,jsonb_set(d,'{visible}','false'));
 perform public.luence_color7_publish(id,v);
 perform set_config('request.jwt.claim.sub',u::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 if public.luence_color7_image(img) is not null then raise exception 'hidden image leak';end if;
 if exists(select 1 from jsonb_array_elements(public.luence_color7_public()) x where x->>'id'=id::text) then raise exception 'hidden color leak';end if;
end;$qa$;
select 'color7 lifecycle and access checks passed' as result;
rollback;