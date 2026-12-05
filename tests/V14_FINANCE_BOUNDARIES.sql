BEGIN;
DO $qa$
DECLARE a uuid:=gen_random_uuid();b uuid;c uuid;svc text;d date:=timezone('America/Sao_Paulo',now())::date;j jsonb;denied boolean;s uuid;
BEGIN
 INSERT INTO auth.users(id,email,email_confirmed_at) VALUES(a,a||'@v14-qa.invalid',now());
 INSERT INTO public.luence_admin_users(user_id) VALUES(a);
 PERFORM set_config('request.jwt.claim.sub',a::text,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
 SELECT id INTO svc FROM public.luence_services WHERE active LIMIT 1;
 s:=public.luence_admin3_open_cash(0,'Synthetic V14');
 INSERT INTO public.luence_bookings(customer_name,customer_phone,service_id,service_name,service_amount_cents,duration_minutes,booking_date,booking_time,status,payment_status) VALUES('Synthetic V14 A','61999990000',svc,'Synthetic V14',8650,30,d,time '08:00','confirmed','unpaid') RETURNING id INTO b;
 j:=public.luence_admin3_checkout(gen_random_uuid(),b,'[{"method":"cash","amount_cents":8650}]',10000,d,'Synthetic V14 cash');
 IF (j->>'change_cents')::int<>1350 THEN RAISE EXCEPTION 'FIN-02 exact cash change'; END IF;
 INSERT INTO public.luence_bookings(customer_name,customer_phone,service_id,service_name,service_amount_cents,duration_minutes,booking_date,booking_time,status,payment_status) VALUES('Synthetic V14 B','61999990001',svc,'Synthetic V14',10000,30,d,time '09:00','confirmed','unpaid') RETURNING id INTO c;
 denied:=false;BEGIN PERFORM public.luence_admin3_checkout(gen_random_uuid(),c,'[{"method":"pix","amount_cents":11000}]',0,d,'Synthetic invalid');EXCEPTION WHEN others THEN denied:=true;END;
 IF NOT denied OR EXISTS(SELECT 1 FROM luence_admin_private.receipts WHERE target_id=c) THEN RAISE EXCEPTION 'FIN-02 electronic overpayment persisted'; END IF;
 j:=public.luence_admin3_checkout(gen_random_uuid(),c,'[{"method":"pix","amount_cents":4000},{"method":"cash","amount_cents":6000}]',10000,d,'Synthetic V14 split');
 IF (j->>'change_cents')::int<>4000 THEN RAISE EXCEPTION 'FIN-02 exact split change'; END IF;
 IF EXISTS(SELECT 1 FROM generate_series(date '2026-12-30',date '2027-01-03',interval '1 day') x WHERE public.luence_is_open_day(x::date)=public.luence_is_open_day(x::date+1)) THEN RAISE EXCEPTION 'SCH-01 year boundary parity'; END IF;
END;$qa$;
SELECT 'PASS FIN-02 exact cash and split change, electronic overpayment rollback; SCH-01 year-boundary alternation';
ROLLBACK;
