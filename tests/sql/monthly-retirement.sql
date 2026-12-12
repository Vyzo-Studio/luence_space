\set ON_ERROR_STOP on
do $$begin
 if (select count(*) from public.ls_services where active)<>3 then raise exception 'Catalog count';end if;
 if not exists(select 1 from public.ls_services where id='alongamento' and not active and price_cents=8500) then raise exception 'Historical service lost';end if;
 if has_function_privilege('anon','public.ls_book(jsonb)','execute') then raise exception 'Guest book grant';end if;
 if not ls_private.monthly_day('2026-12-12','2026-12-01') or ls_private.monthly_day('2026-12-13','2026-12-01') or not ls_private.monthly_day('2027-01-31','2026-12-01') or ls_private.monthly_day('2027-01-30','2026-12-01') or not ls_private.monthly_day('2027-02-28','2026-12-01') or not ls_private.monthly_day('2027-03-01','2026-12-01') then raise exception 'Parity mismatch';end if;
 if exists(select 1 from public.ls_schedule where release_ready or guest_enabled or start_time<>'08:00' or end_time<>'18:30') then raise exception 'Unsafe schedule';end if;
end$$;
\echo MONTHLY AND RETIREMENT PASS
