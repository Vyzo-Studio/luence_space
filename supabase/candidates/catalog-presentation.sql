begin;
create or replace function public.ls_catalog() returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(to_jsonb(s)||jsonb_build_object('promotional',true,'inclusions',case when s.id in('alongamento','molde-f1','blindagem') then jsonb_build_array('Esmaltação','Cutilagem russa') else '[]'::jsonb end) order by sort_order),'[]'::jsonb) from public.ls_services s where active
$$;
revoke all on function public.ls_catalog() from public;
grant execute on function public.ls_catalog() to anon,authenticated;
notify pgrst,'reload schema';
commit;
