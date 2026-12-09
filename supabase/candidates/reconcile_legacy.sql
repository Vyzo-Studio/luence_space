-- Only after private backup and restore proof. Preserve original rows; never auto-link by phone.
begin;
insert into public.ls_legacy_archive(source_table,source_key,record,row_digest)
select 'luence_bookings',b.id::text,to_jsonb(b),encode(extensions.digest(to_jsonb(b)::text,'sha256'),'hex') from public.luence_bookings b
on conflict(source_table,source_key) do nothing;
insert into public.ls_legacy_archive(source_table,source_key,record,row_digest)
select 'luence_services',s.id,to_jsonb(s),encode(extensions.digest(to_jsonb(s)::text,'sha256'),'hex') from public.luence_services s
on conflict(source_table,source_key) do nothing;
insert into public.ls_legacy_archive(source_table,source_key,record,row_digest)
select 'luence_blocked_slots',b.id::text,to_jsonb(b),encode(extensions.digest(to_jsonb(b)::text,'sha256'),'hex') from public.luence_blocked_slots b
on conflict(source_table,source_key) do nothing;
do $$begin
 if (select count(*) from public.luence_bookings)<>(select count(*) from public.ls_legacy_archive where source_table='luence_bookings') then raise exception 'Legacy booking count mismatch';end if;
 if exists(select 1 from public.luence_bookings b join public.ls_legacy_archive a on a.source_table='luence_bookings' and a.source_key=b.id::text where a.row_digest<>encode(extensions.digest(to_jsonb(b)::text,'sha256'),'hex')) then raise exception 'Legacy booking digest mismatch';end if;
 if (select count(*) from public.luence_services)<>(select count(*) from public.ls_legacy_archive where source_table='luence_services') then raise exception 'Legacy services mismatch';end if;
 if (select count(*) from public.luence_blocked_slots)<>(select count(*) from public.ls_legacy_archive where source_table='luence_blocked_slots') then raise exception 'Legacy block mismatch';end if;
end$$;
-- Keep release_ready=false. Any future legacy booking or block must be manually reconciled before enabling.
commit;
