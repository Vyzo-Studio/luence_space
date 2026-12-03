CREATE OR REPLACE FUNCTION public.luence_admin3_appointments(p_start date, p_end date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 perform luence_membership_private.require_admin();
 if p_start is null or p_end is null or p_end<p_start or p_end-p_start>31 then raise exception 'Período inválido.';end if;
 perform public.luence_expire_pending();
 return coalesce((select jsonb_agg(to_jsonb(q) order by q.booking_date,q.booking_time) from (
 select b.id,b.customer_name,b.customer_phone,b.payment_method,b.service_name,b.booking_date,b.booking_time,b.duration_minutes,b.status,b.payment_status,b.service_amount_cents,b.expires_at,
 (select c.plan_name from luence_membership_private.booking_links l join luence_membership_private.contracts c on c.id=l.contract_id where l.booking_id=b.id) as plan_name,
 case when b.payment_status='paid' then b.service_amount_cents else coalesce((select sum(p.amount_cents) from luence_admin_private.receipt_batches x join luence_admin_private.receipt_parts p on p.batch_id=x.id where x.booking_id=b.id),0) end as paid_cents
 from public.luence_bookings b where b.booking_date between p_start and p_end
 ) q),'[]'::jsonb);
end; $function$;
revoke all on function public.luence_admin3_appointments(date,date) from public,anon;
grant execute on function public.luence_admin3_appointments(date,date) to authenticated;
