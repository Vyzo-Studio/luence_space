begin;
do $qa$
declare a uuid:=gen_random_uuid();u uuid:=gen_random_uuid();bid uuid;d date:=date '2099-12-29';svc text;j jsonb;denied boolean:=false;
begin
 insert into auth.users(id,email,email_confirmed_at) values(a,a||'@luence-unifiedqa.invalid',now()),(u,u||'@luence-unifiedqa.invalid',now());
 insert into public.luence_admin_users(user_id) values(a);
 select id into svc from public.luence_services where active limit 1;
 insert into public.luence_bookings(customer_name,customer_phone,service_id,service_name,service_amount_cents,duration_minutes,booking_date,booking_time,status,payment_status) values('QA unificado','61999999999',svc,'QA',1000,30,d,time '08:00','confirmed','unpaid') returning id into bid;
 perform set_config('request.jwt.claim.sub',u::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 begin perform public.luence_admin3_appointments(d,d);exception when insufficient_privilege then denied:=true;end;if not denied then raise exception 'nonadmin access';end if;
 perform set_config('request.jwt.claim.sub',a::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
 j:=public.luence_admin3_appointments(d,d);
 if not exists(select 1 from jsonb_array_elements(j) x where x->>'id'=bid::text and x->>'customer_phone'='61999999999' and (x->>'paid_cents')::int=0) then raise exception 'missing booking contact';end if;
end;$qa$;
select 'unified agenda readback passed' as result;
rollback;