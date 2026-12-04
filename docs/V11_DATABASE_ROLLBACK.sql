-- Restore exact function definitions from pre-release baseline; grant matrix captured before V11.
CREATE OR REPLACE FUNCTION public.luence_admin_block_interval(p_booking_date date, p_start_time time without time zone, p_end_time time without time zone, p_reason text DEFAULT NULL::text)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_time time;
  v_count integer := 0;
  v_lock_key bigint;
begin
  if not public.luence_is_admin() then
    raise exception 'Acesso não autorizado.';
  end if;

  if p_booking_date is null or p_start_time is null or p_end_time is null then
    raise exception 'Data e período são obrigatórios.';
  end if;

  if p_start_time < time '08:00'
     or p_end_time > time '18:00'
     or p_end_time <= p_start_time
     or extract(minute from p_start_time) not in (0,30)
     or extract(minute from p_end_time) not in (0,30)
     or extract(second from p_start_time) <> 0
     or extract(second from p_end_time) <> 0 then
    raise exception 'Período inválido.';
  end if;

  v_lock_key := hashtextextended('luence|' || p_booking_date::text, 0);
  perform pg_advisory_xact_lock(v_lock_key);
  perform public.luence_expire_pending();

  v_time := p_start_time;
  while v_time < p_end_time loop
    if public.luence_interval_has_conflict(p_booking_date, v_time, 30) then
      raise exception 'Existe uma reserva ou bloqueio ativo no período selecionado.';
    end if;
    v_time := v_time + interval '30 minutes';
  end loop;

  v_time := p_start_time;
  while v_time < p_end_time loop
    insert into public.luence_blocked_slots (booking_date, booking_time, reason, created_by)
    values (p_booking_date, v_time, nullif(trim(coalesce(p_reason,'')),''), auth.uid());
    v_count := v_count + 1;
    v_time := v_time + interval '30 minutes';
  end loop;

  return v_count;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.luence_color7_image(p_id uuid)
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare allowed boolean;
begin
 allowed:=coalesce(public.luence_is_admin(),false) or exists(select 1 from luence_membership_private.color7_entries e where e.published is not null and (e.published->>'visible')::boolean and not (e.published->>'archived')::boolean and p_id::text in (e.published->>'bottle',e.published->>'nail'));
 allowed:=allowed or exists(select 1 from luence_membership_private.cms6_state s cross join lateral jsonb_array_elements(s.published->'works') w where (w->>'visible')::boolean and not (w->>'archived')::boolean and w->>'image'='asset:'||p_id::text);
 if not allowed then return null;end if;
 return (select replace(encode(jpeg,'base64'),E'\n','') from luence_membership_private.color7_assets where id=p_id);
end;$function$
;

CREATE OR REPLACE FUNCTION public.luence_get_unavailable_slots(p_service_id text, p_start_date date, p_end_date date)
 RETURNS TABLE(booking_date date, booking_time time without time zone, slot_status text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_duration integer;
begin
  perform public.luence_expire_pending();

  select s.duration_minutes
  into v_duration
  from public.luence_services s
  where s.id = p_service_id and s.active = true;

  if v_duration is null then
    raise exception 'Serviço inválido.';
  end if;

  if p_start_date is null or p_end_date is null or p_end_date < p_start_date then
    raise exception 'Período inválido.';
  end if;

  if p_end_date > p_start_date + 31 then
    raise exception 'Período muito grande.';
  end if;

  return query
  select
    d::date,
    (time '00:00' + make_interval(mins => m))::time,
    case
      when not public.luence_is_open_day(d::date) then 'closed'
      when (time '00:00' + make_interval(mins => m))::time + make_interval(mins => v_duration) > time '18:00' then 'outside_hours'
      when public.luence_interval_has_conflict(d::date, (time '00:00' + make_interval(mins => m))::time, v_duration) then 'unavailable'
      else 'available'
    end::text
  from generate_series(p_start_date::timestamp, p_end_date::timestamp, interval '1 day') d
  cross join generate_series(480, 1050, 30) m
  where
    not public.luence_is_open_day(d::date)
    or (time '00:00' + make_interval(mins => m))::time + make_interval(mins => v_duration) > time '18:00'
    or public.luence_interval_has_conflict(d::date, (time '00:00' + make_interval(mins => m))::time, v_duration)
  order by 1, 2;
end;
$function$
;
GRANT EXECUTE ON FUNCTION public.luence_color7_public() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.luence_color7_admin() TO authenticated;
GRANT EXECUTE ON FUNCTION public.luence_color7_publish(uuid,bigint) TO authenticated;
GRANT EXECUTE ON FUNCTION public.luence_color7_save(uuid,bigint,jsonb) TO authenticated;
GRANT EXECUTE ON FUNCTION public.luence_color9_book_guest(text,text,text,date,time,uuid) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.luence_color9_book_member(uuid,uuid,text,date,time,uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.luence_color9_confirm(uuid,bigint,text,text,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.luence_color9_import(jsonb) TO authenticated;
