-- Isolated assertions; execute with transaction rollback.
DO $$ DECLARE d date:=date '2031-01-01'; BEGIN
 IF public.luence_is_open_day(d) THEN d:=d+1; END IF;
 IF luence_membership_private.schedule12_allowed(d,time '13:00',30) THEN RAISE EXCEPTION 'off day open'; END IF;
 INSERT INTO luence_membership_private.schedule12_exceptions(day,kind,start_min,end_min,actor) VALUES(d,'open',780,1020,'00000000-0000-4000-8000-000000000012');
 IF NOT luence_membership_private.schedule12_allowed(d,time '13:00',60) OR luence_membership_private.schedule12_allowed(d,time '16:30',60) THEN RAISE EXCEPTION 'window bounds'; END IF;
 INSERT INTO luence_membership_private.schedule12_exceptions(day,kind,start_min,end_min,actor) VALUES(d,'block',840,900,'00000000-0000-4000-8000-000000000012');
 IF luence_membership_private.schedule12_allowed(d,time '13:30',60) OR NOT luence_membership_private.schedule12_allowed(d,time '15:00',30) OR NOT public.luence_is_open_day(d+1) THEN RAISE EXCEPTION 'block/anchor'; END IF;
 UPDATE luence_membership_private.schedule12_exceptions SET active=false WHERE day=d AND kind='open';
 IF luence_membership_private.schedule12_allowed(d,time '15:00',30) THEN RAISE EXCEPTION 'removal'; END IF;
 IF has_function_privilege('anon','public.luence_schedule12_admin_save(uuid,date[],text,integer,integer,text)','EXECUTE') OR NOT has_function_privilege('anon','public.luence_schedule12_availability(text,date,date)','EXECUTE') THEN RAISE EXCEPTION 'grants'; END IF;
END $$;
SELECT 'V12 window, precedence, parity, removal, grants PASS' AS result;