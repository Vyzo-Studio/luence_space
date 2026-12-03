CREATE OR REPLACE FUNCTION public.luence_interval_has_conflict(p_booking_date date, p_booking_time time without time zone, p_duration_minutes integer)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_start timestamp; v_end timestamp;
begin
 if p_booking_date is null or p_booking_time is null or p_duration_minutes is null or p_duration_minutes<=0 or p_duration_minutes>600 then return true; end if;
 v_start:=p_booking_date+p_booking_time;
 v_end:=v_start+make_interval(mins=>p_duration_minutes);
 if p_booking_time<time '08:00' or v_end>p_booking_date+time '18:00' or extract(minute from p_booking_time) not in (0,30) or extract(second from p_booking_time)<>0 then return true;end if;
 return exists(select 1 from public.luence_bookings b where (b.status in ('confirmed','completed') or (b.status='pending' and b.expires_at>now())) and (b.booking_date+b.booking_time)<v_end and (b.booking_date+b.booking_time+make_interval(mins=>b.duration_minutes))>v_start)
 or exists(select 1 from public.luence_blocked_slots bs where (bs.booking_date+bs.booking_time)<v_end and (bs.booking_date+bs.booking_time+interval '30 minutes')>v_start);
end;$function$
;
