-- Isolated restored database only. Assert the final schema and privileges.
DO $qa$
DECLARE n integer;
BEGIN
 SELECT count(*) INTO n FROM pg_class c JOIN pg_namespace s ON s.oid=c.relnamespace
 WHERE c.relkind='r' AND (s.nspname IN ('luence_admin_private','luence_membership_private') OR (s.nspname='public' AND c.relname LIKE 'luence_%'));
 IF n<>32 THEN RAISE EXCEPTION 'Unexpected Luence table count %',n; END IF;
 IF EXISTS(SELECT 1 FROM pg_class c JOIN pg_namespace s ON s.oid=c.relnamespace
 WHERE c.relkind='r' AND (s.nspname IN ('luence_admin_private','luence_membership_private') OR (s.nspname='public' AND c.relname LIKE 'luence_%'))
 AND (NOT c.relrowsecurity OR has_table_privilege('anon',c.oid,'SELECT,INSERT,UPDATE,DELETE') OR has_table_privilege('authenticated',c.oid,'SELECT,INSERT,UPDATE,DELETE'))) THEN
 RAISE EXCEPTION 'Direct table privilege or missing RLS'; END IF;
 IF EXISTS(SELECT 1 FROM pg_proc p JOIN pg_namespace s ON s.oid=p.pronamespace WHERE s.nspname='public'
 AND p.proname IN ('luence_color7_public','luence_color7_admin','luence_color7_publish','luence_color7_save','luence_color9_book_guest','luence_color9_book_member','luence_color9_confirm','luence_color9_import')
 AND (has_function_privilege('anon',p.oid,'EXECUTE') OR has_function_privilege('authenticated',p.oid,'EXECUTE'))) THEN RAISE EXCEPTION 'Retired RPC executable'; END IF;
 IF NOT has_function_privilege('anon','public.luence_schedule12_availability(text,date,date)','EXECUTE') THEN RAISE EXCEPTION 'Public scheduling unavailable'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.luence_bookings WHERE status='pending') THEN RAISE EXCEPTION 'Synthetic booking lost in restore'; END IF;
END;$qa$;
