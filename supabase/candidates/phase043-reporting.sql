begin;
create function public.ls_admin_snapshot_reports(p_from date,p_to date) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare a timestamptz; z timestamptz;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('commercial');
 if p_from is null or p_to is null or p_to<p_from or p_to-p_from>366 then raise exception 'Invalid report period';end if;
 a:=p_from::timestamp at time zone 'America/Sao_Paulo';z:=(p_to+1)::timestamp at time zone 'America/Sao_Paulo';
 return jsonb_build_object(
 'extras_booked',(select coalesce(jsonb_agg(to_jsonb(q) order by q.name),'[]') from (
 select x->>'id' id,x->>'name' name,count(*) count,
 count(*) filter(where b.status='completed') completed_count,
 sum((x->>'price_cents')::bigint) snapshot_cents
 from public.ls_bookings b cross join lateral jsonb_array_elements(b.extras_snapshot) x
 where b.day between p_from and p_to and b.status in('pending','confirmed','completed')
 group by x->>'id',x->>'name') q),
 'booking_refunds_by_service',(select coalesce(jsonb_agg(to_jsonb(q) order by q.service_name),'[]') from (
 select b.service_id,b.service_name,sum(r.amount_cents)::bigint refund_cents,count(*) refund_count
 from public.ls_refunds r join public.ls_bookings b on b.id=r.booking_id where r.created_at>=a and r.created_at<z group by b.service_id,b.service_name) q));
end $$;
revoke all on function public.ls_admin_snapshot_reports(date,date) from public,anon,authenticated;
grant execute on function public.ls_admin_snapshot_reports(date,date) to authenticated;
notify pgrst,'reload schema';
commit;
