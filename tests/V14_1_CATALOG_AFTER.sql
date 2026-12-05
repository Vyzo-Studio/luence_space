DO $$ DECLARE p record; BEGIN
 IF (SELECT count(*) FROM luence_membership_private.color7_entries WHERE id='00000000-0000-4000-8000-000000000143')<>1 OR (SELECT count(*) FROM luence_membership_private.color7_assets WHERE id='00000000-0000-4000-8000-000000000141')<>1 THEN RAISE EXCEPTION 'Historical data lost';END IF;
 IF (SELECT id FROM public.haus_qa_sentinel)<>42 THEN RAISE EXCEPTION 'Sentinel changed';END IF;
 FOR p IN SELECT oid,proname FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname IN ('luence_color7_public','luence_color7_admin','luence_color7_publish','luence_color7_save','luence_color9_book_guest','luence_color9_book_member','luence_color9_confirm','luence_color9_import') LOOP
 IF has_function_privilege('anon',p.oid,'EXECUTE') OR has_function_privilege('authenticated',p.oid,'EXECUTE') THEN RAISE EXCEPTION 'Retired RPC still accessible';END IF;
 END LOOP;
 IF NOT has_function_privilege('anon','public.luence_color7_image(uuid)','EXECUTE') THEN RAISE EXCEPTION 'Portfolio image endpoint unavailable';END IF;
END $$;
SET ROLE anon;
DO $$ DECLARE denied boolean:=false; BEGIN IF public.luence_color7_image('00000000-0000-4000-8000-000000000141') IS NOT NULL THEN RAISE EXCEPTION 'Retired image still publicly accessible';END IF; BEGIN PERFORM public.luence_color7_public(); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END; IF NOT denied THEN RAISE EXCEPTION 'Retired catalog still public';END IF;END $$;
RESET ROLE;
SET ROLE authenticated;
DO $$ BEGIN IF public.luence_color7_image('00000000-0000-4000-8000-000000000141') IS NOT NULL THEN RAISE EXCEPTION 'Retired image accessible to customer';END IF;END $$;
RESET ROLE;
SELECT 'PASS C02 historical records preserved, all eight catalog RPC grants removed, catalog-only image denied, portfolio endpoint retained, synthetic HAUS sentinel unchanged';
