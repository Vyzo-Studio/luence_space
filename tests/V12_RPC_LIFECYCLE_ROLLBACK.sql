DO $$
DECLARE d date; v_admin uuid:=gen_random_uuid(); v_customer uuid:=gen_random_uuid(); v_service text:='qa-v12-'||gen_random_uuid()::text; v_open uuid; v_block uuid; v_book uuid; j jsonb; rejected boolean; n date:=timezone('America/Sao_Paulo',now())::date;
BEGIN
 SELECT x::date INTO d FROM generate_series((n+1)::timestamp,(n+30)::timestamp,interval '1 day') x
 WHERE NOT public.luence_is_open_day(x::date)
 AND NOT EXISTS(SELECT 1 FROM public.luence_bookings b WHERE b.booking_date=x::date)
 AND NOT EXISTS(SELECT 1 FROM public.luence_blocked_slots b WHERE b.booking_date=x::date) LIMIT 1;
 IF d IS NULL THEN RAISE EXCEPTION 'No isolated day within horizon'; END IF;
 INSERT INTO auth.users(id,email,email_confirmed_at) VALUES(v_admin,'qa-v12-'||v_admin::text||'@example.invalid',now()),(v_customer,'qa-v12-'||v_customer::text||'@example.invalid',now());
 INSERT INTO public.luence_admin_users(user_id) VALUES(v_admin);
 INSERT INTO public.luence_services(id,name,price_cents,duration_minutes) VALUES(v_service,v_service,100,60);
 PERFORM set_config('request.jwt.claim.sub',v_customer::text,true);
 rejected:=false;
 BEGIN PERFORM public.luence_schedule12_admin_save(NULL,ARRAY[d],'open',780,1020,'QA'); EXCEPTION WHEN insufficient_privilege THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'Unauthorized schedule change accepted'; END IF;
 j:=public.luence_schedule12_availability(v_service,d,d);
 IF jsonb_array_length(j->'days'->0->'slots')<>0 THEN RAISE EXCEPTION 'Closed day leak'; END IF;
 PERFORM set_config('request.jwt.claim.sub',v_admin::text,true);
 j:=public.luence_schedule12_admin_save(NULL,ARRAY[d],'open',780,1020,'QA');
 v_open:=(j->>0)::uuid;
 j:=public.luence_schedule12_admin_save(NULL,ARRAY[d],'block',840,900,'QA');
 v_block:=(j->>0)::uuid;
 j:=public.luence_schedule12_availability(v_service,d,d);
 IF j->'days'->0->'slots' <> '["13:00","15:00","15:30","16:00"]'::jsonb THEN RAISE EXCEPTION 'Unexpected slots: %',j; END IF;
 PERFORM set_config('request.jwt.claim.sub','',true);
 rejected:=false;
 BEGIN PERFORM public.luence_create_booking_request('QA V12','61999990000',v_service,d,time '13:30'); EXCEPTION WHEN raise_exception THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'Cross-block booking accepted'; END IF;
 v_book:=public.luence_create_booking_request('QA V12','61999990000',v_service,d,time '13:00');
 rejected:=false;
 BEGIN PERFORM public.luence_create_booking_request('QA V12 2','61999990001',v_service,d,time '13:00'); EXCEPTION WHEN raise_exception THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'Overlap accepted'; END IF;
 PERFORM set_config('request.jwt.claim.sub',v_admin::text,true);
 rejected:=false;
 BEGIN PERFORM public.luence_schedule12_admin_remove(v_open); EXCEPTION WHEN raise_exception THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'Removal destroyed active hold'; END IF;
 PERFORM public.luence_admin_confirm_booking(v_book);
 rejected:=false;
 BEGIN PERFORM public.luence_schedule12_admin_save(NULL,ARRAY[d],'block',0,1440,'QA conflict'); EXCEPTION WHEN raise_exception THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'Closure destroyed confirmed booking'; END IF;
 PERFORM public.luence_admin_cancel_booking(v_book);
 PERFORM public.luence_schedule12_admin_remove(v_open);
 PERFORM public.luence_schedule12_admin_remove(v_block);
 j:=public.luence_schedule12_availability(v_service,d,d);
 IF jsonb_array_length(j->'days'->0->'slots')<>0 OR NOT public.luence_is_open_day(d+1) THEN RAISE EXCEPTION 'Removal or parity failed'; END IF;
END $$;
SELECT 'V12 isolated RPC lifecycle and authorization PASS' AS result;