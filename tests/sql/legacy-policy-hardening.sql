\set ON_ERROR_STOP on
do $$begin
 if not exists(select 1 from public.ls_schedule where step=30 and horizon=30 and hold=5 and not guest_enabled) then raise exception 'Recovered schedule mismatch';end if;
 if has_table_privilege('authenticated','ls_private.intake_policy_history','select') then raise exception 'Policy history accessible';end if;
end$$;
\echo RECOVERED POLICY PASS
