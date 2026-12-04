-- V12 additive release candidate; run with rollback before production promotion.
-- Existing resource: one studio/professional. Grid: 30 minutes, same-day windows.
CREATE TABLE luence_membership_private.schedule12_exceptions(
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), day date NOT NULL,
 kind text NOT NULL CHECK(kind IN ('open','block')),
 start_min integer NOT NULL CHECK(start_min BETWEEN 0 AND 1410 AND start_min%30=0),
 end_min integer NOT NULL CHECK(end_min BETWEEN 30 AND 1440 AND end_min%30=0 AND end_min>start_min),
 reason text NOT NULL DEFAULT '' CHECK(char_length(reason)<=120),
 actor uuid NOT NULL, updated_at timestamptz NOT NULL DEFAULT now(),
 active boolean NOT NULL DEFAULT true
);
CREATE INDEX schedule12_day_idx ON luence_membership_private.schedule12_exceptions(day) WHERE active;
ALTER TABLE luence_membership_private.schedule12_exceptions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON luence_membership_private.schedule12_exceptions FROM PUBLIC,anon,authenticated;
CREATE TABLE luence_membership_private.schedule12_audit(
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, actor uuid NOT NULL,
 action text NOT NULL, before_state jsonb, after_state jsonb, created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE luence_membership_private.schedule12_audit ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON luence_membership_private.schedule12_audit FROM PUBLIC,anon,authenticated;
CREATE FUNCTION luence_membership_private.schedule12_allowed(p_day date,p_start time,p_duration integer)
RETURNS boolean LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT coalesce(p_day IS NOT NULL AND p_start IS NOT NULL AND p_duration BETWEEN 30 AND 1440
 AND p_duration%30=0 AND extract(second FROM p_start)=0 AND extract(minute FROM p_start) IN(0,30)
 AND p_day+p_start+make_interval(mins=>p_duration)<=p_day+interval '1 day'
 AND NOT EXISTS(
 SELECT 1 FROM generate_series((extract(epoch FROM p_start)/60)::int,(extract(epoch FROM p_start)/60)::int+p_duration-30,30) m
 WHERE NOT ((public.luence_is_open_day(p_day) AND m>=480 AND m+30<=1080)
 OR EXISTS(SELECT 1 FROM luence_membership_private.schedule12_exceptions e WHERE e.active AND e.day=p_day AND e.kind='open' AND e.start_min<=m AND e.end_min>=m+30))
 OR EXISTS(SELECT 1 FROM luence_membership_private.schedule12_exceptions e WHERE e.active AND e.day=p_day AND e.kind='block' AND e.start_min<m+30 AND e.end_min>m)
 OR EXISTS(SELECT 1 FROM public.luence_blocked_slots b WHERE b.booking_date=p_day AND extract(epoch FROM b.booking_time)/60=m)
 ),false)
$$;
REVOKE ALL ON FUNCTION luence_membership_private.schedule12_allowed(date,time,integer) FROM PUBLIC,anon,authenticated;
CREATE OR REPLACE FUNCTION public.luence_interval_has_conflict(p_booking_date date,p_booking_time time,p_duration_minutes integer)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT NOT luence_membership_private.schedule12_allowed(p_booking_date,p_booking_time,p_duration_minutes)
 OR EXISTS(SELECT 1 FROM public.luence_bookings b WHERE (b.status IN ('confirmed','completed') OR (b.status='pending' AND b.expires_at>now()))
 AND b.booking_date+b.booking_time < p_booking_date+p_booking_time+make_interval(mins=>p_duration_minutes)
 AND b.booking_date+b.booking_time+make_interval(mins=>b.duration_minutes)>p_booking_date+p_booking_time)
$$;
CREATE FUNCTION public.luence_schedule12_availability(p_service_id text,p_start date,p_end date)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE d integer; n timestamp:=timezone('America/Sao_Paulo',now());
BEGIN
 SELECT duration_minutes INTO d FROM public.luence_services WHERE id=p_service_id AND active;
 IF d IS NULL OR p_start IS NULL OR p_end IS NULL OR p_end<p_start OR p_end>p_start+31 OR p_start<n::date OR p_end>n::date+30 THEN RAISE EXCEPTION 'Serviço ou data inválida.'; END IF;
 RETURN jsonb_build_object('today',n::date,'horizon',n::date+30,'anchor','2026-10-03','days',coalesce((
 SELECT jsonb_agg(jsonb_build_object('date',day::date,'regular',public.luence_is_open_day(day::date),'extra',EXISTS(SELECT 1 FROM luence_membership_private.schedule12_exceptions e WHERE e.active AND e.day=day::date AND e.kind='open'),'slots',coalesce((
 SELECT jsonb_agg(to_char(t,'HH24:MI') ORDER BY t) FROM generate_series(day,day+interval '23 hours 30 minutes',interval '30 minutes') t
 WHERE t>n AND NOT public.luence_interval_has_conflict(day::date,t::time,d)
 ),'[]'::jsonb)) ORDER BY day) FROM generate_series(p_start::timestamp,p_end::timestamp,interval '1 day') day
 ),'[]'::jsonb));
END; $$;
REVOKE ALL ON FUNCTION public.luence_schedule12_availability(text,date,date) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.luence_schedule12_availability(text,date,date) TO anon,authenticated;
CREATE FUNCTION public.luence_schedule12_admin_list(p_start date,p_end date)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM luence_membership_private.require_admin();
 IF p_start IS NULL OR p_end IS NULL OR p_end<p_start OR p_end>p_start+366 THEN RAISE EXCEPTION 'Período inválido.'; END IF;
 RETURN coalesce((SELECT jsonb_agg(to_jsonb(e) ORDER BY day,start_min) FROM luence_membership_private.schedule12_exceptions e WHERE active AND day BETWEEN p_start AND p_end),'[]'::jsonb);
END; $$;
CREATE FUNCTION public.luence_schedule12_admin_save(p_id uuid,p_days date[],p_kind text,p_start integer,p_end integer,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE d date; old luence_membership_private.schedule12_exceptions%ROWTYPE; v uuid; ids uuid[]:='{}'; n timestamp:=timezone('America/Sao_Paulo',now());
BEGIN
 PERFORM luence_membership_private.require_admin();
 IF p_days IS NULL OR cardinality(p_days) NOT BETWEEN 1 AND 31 OR array_position(p_days,NULL) IS NOT NULL OR p_kind IS NULL OR p_kind NOT IN ('open','block') OR p_start IS NULL OR p_end IS NULL OR p_start<0 OR p_end>1440 OR p_start>=p_end OR p_start%30<>0 OR p_end%30<>0 OR char_length(coalesce(p_reason,''))>120 THEN RAISE EXCEPTION 'Período inválido.'; END IF;
 IF p_id IS NOT NULL THEN
 SELECT * INTO old FROM luence_membership_private.schedule12_exceptions WHERE id=p_id AND active;
 IF NOT FOUND OR cardinality(p_days)<>1 THEN RAISE EXCEPTION 'Exceção inexistente ou edição inválida.'; END IF;
 END IF;
 FOR d IN SELECT DISTINCT x FROM unnest(p_days || CASE WHEN p_id IS NULL THEN '{}'::date[] ELSE ARRAY[old.day] END) x ORDER BY x LOOP
 PERFORM pg_advisory_xact_lock(hashtextextended('luence|'||d::text,0));
 END LOOP;
 IF p_id IS NOT NULL THEN
 IF NOT EXISTS(SELECT 1 FROM luence_membership_private.schedule12_exceptions WHERE id=p_id AND active AND updated_at=old.updated_at) THEN RAISE EXCEPTION 'Exceção alterada. Atualize.'; END IF;
 UPDATE luence_membership_private.schedule12_exceptions SET active=false WHERE id=p_id;
 END IF;
 FOR d IN SELECT DISTINCT x FROM unnest(p_days) x ORDER BY x LOOP
 IF d<n::date OR d>n::date+366 THEN RAISE EXCEPTION 'Data inválida.'; END IF;
 IF EXISTS(SELECT 1 FROM luence_membership_private.schedule12_exceptions e WHERE active AND day=d AND kind=p_kind AND start_min<p_end AND end_min>p_start) THEN RAISE EXCEPTION 'Existe uma exceção sobreposta.'; END IF;
 INSERT INTO luence_membership_private.schedule12_exceptions(day,kind,start_min,end_min,reason,actor) VALUES(d,p_kind,p_start,p_end,btrim(coalesce(p_reason,'')),auth.uid()) RETURNING id INTO v;
 ids:=array_append(ids,v);
 INSERT INTO luence_membership_private.schedule12_audit(actor,action,before_state,after_state) SELECT auth.uid(),CASE WHEN p_id IS NULL THEN 'create' ELSE 'edit' END,CASE WHEN p_id IS NULL THEN NULL ELSE to_jsonb(old) END,to_jsonb(e) FROM luence_membership_private.schedule12_exceptions e WHERE id=v;
 END LOOP;
 IF EXISTS(SELECT 1 FROM public.luence_bookings b WHERE b.booking_date=ANY(p_days || CASE WHEN p_id IS NULL THEN '{}'::date[] ELSE ARRAY[old.day] END) AND (b.status='confirmed' OR (b.status='pending' AND b.expires_at>now())) AND b.booking_date+b.booking_time>n AND NOT luence_membership_private.schedule12_allowed(b.booking_date,b.booking_time,b.duration_minutes)) THEN RAISE EXCEPTION 'Existe uma reserva ou bloqueio ativo no período selecionado. Resolva os agendamentos antes de alterar.'; END IF;
 RETURN to_jsonb(ids);
END; $$;
CREATE FUNCTION public.luence_schedule12_admin_remove(p_id uuid)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE old luence_membership_private.schedule12_exceptions%ROWTYPE;
BEGIN
 PERFORM luence_membership_private.require_admin();
 SELECT * INTO old FROM luence_membership_private.schedule12_exceptions WHERE id=p_id AND active;
 IF NOT FOUND THEN RAISE EXCEPTION 'Exceção inexistente.'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('luence|'||old.day::text,0));
 UPDATE luence_membership_private.schedule12_exceptions SET active=false,updated_at=now() WHERE id=p_id AND active AND updated_at=old.updated_at;
 IF NOT FOUND THEN RAISE EXCEPTION 'Exceção alterada. Atualize.'; END IF;
 IF EXISTS(SELECT 1 FROM public.luence_bookings b WHERE b.booking_date=old.day AND (b.status='confirmed' OR (b.status='pending' AND b.expires_at>now())) AND b.booking_date+b.booking_time>timezone('America/Sao_Paulo',now()) AND NOT luence_membership_private.schedule12_allowed(b.booking_date,b.booking_time,b.duration_minutes)) THEN RAISE EXCEPTION 'Existe uma reserva ou bloqueio ativo no período selecionado. Resolva os agendamentos antes de alterar.'; END IF;
 INSERT INTO luence_membership_private.schedule12_audit(actor,action,before_state) VALUES(auth.uid(),'remove',to_jsonb(old));
 RETURN true;
END; $$;
REVOKE ALL ON FUNCTION public.luence_schedule12_admin_list(date,date),public.luence_schedule12_admin_save(uuid,date[],text,integer,integer,text),public.luence_schedule12_admin_remove(uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.luence_schedule12_admin_list(date,date),public.luence_schedule12_admin_save(uuid,date[],text,integer,integer,text),public.luence_schedule12_admin_remove(uuid) TO authenticated;
CREATE OR REPLACE FUNCTION public.luence_create_booking_request(p_customer_name text, p_customer_phone text, p_service_id text, p_booking_date date, p_booking_time time without time zone)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_id uuid;
  v_now_local timestamp;
  v_slot_datetime timestamp;
  v_name text;
  v_phone text;
  v_service_name text;
  v_price integer;
  v_duration integer;
  v_lock_key bigint;
begin
  v_now_local := timezone('America/Sao_Paulo', now());
  v_name := trim(coalesce(p_customer_name, ''));
  v_phone := regexp_replace(coalesce(p_customer_phone, ''), '\D', '', 'g');

  if char_length(v_name) < 2 or char_length(v_name) > 80 then
    raise exception 'Informe seu nome corretamente.';
  end if;

  if char_length(v_phone) < 10 or char_length(v_phone) > 13 then
    raise exception 'Informe um telefone válido com DDD.';
  end if;

  select s.name, s.price_cents, s.duration_minutes
  into v_service_name, v_price, v_duration
  from public.luence_services s
  where s.id = p_service_id and s.active = true;

  if v_service_name is null then
    raise exception 'Serviço inválido.';
  end if;

  if p_booking_date is null or p_booking_time is null then
    raise exception 'Data e horário são obrigatórios.';
  end if;

  if p_booking_date is null or p_booking_time is null then raise exception 'Data e horário são obrigatórios.'; end if;

  if p_booking_date < v_now_local::date then
    raise exception 'Não é possível selecionar uma data passada.';
  end if;

  if p_booking_date > v_now_local::date + 30 then
    raise exception 'A data está muito distante.';
  end if;

  v_slot_datetime := p_booking_date + p_booking_time;
  if v_slot_datetime <= v_now_local then
    raise exception 'Esse horário já passou.';
  end if;

  perform public.luence_expire_pending();

  v_lock_key := hashtextextended('luence|' || p_booking_date::text, 0);
  perform pg_advisory_xact_lock(v_lock_key);

  if public.luence_interval_has_conflict(p_booking_date, p_booking_time, v_duration) then
    raise exception 'Esse horário não está mais disponível.';
  end if;

  insert into public.luence_bookings (
    customer_name,
    customer_phone,
    service_id,
    service_name,
    service_amount_cents,
    duration_minutes,
    booking_date,
    booking_time,
    status,
    payment_status,
    expires_at
  )
  values (
    v_name,
    v_phone,
    p_service_id,
    v_service_name,
    v_price,
    v_duration,
    p_booking_date,
    p_booking_time,
    'pending',
    'unpaid',
    now() + interval '5 minutes'
  )
  returning id into v_id;

  return v_id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.luence_admin_create_booking(p_customer_name text, p_customer_phone text, p_service_id text, p_booking_date date, p_booking_time time without time zone)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_id uuid;
  v_now_local timestamp;
  v_name text;
  v_phone text;
  v_service_name text;
  v_price integer;
  v_duration integer;
  v_lock_key bigint;
begin
  if not public.luence_is_admin() then
    raise exception 'Acesso não autorizado.';
  end if;

  v_now_local := timezone('America/Sao_Paulo', now());
  v_name := trim(coalesce(p_customer_name, ''));
  v_phone := regexp_replace(coalesce(p_customer_phone, ''), '\D', '', 'g');

  if char_length(v_name) < 2 or char_length(v_name) > 80 then
    raise exception 'Nome inválido.';
  end if;

  if char_length(v_phone) < 10 or char_length(v_phone) > 13 then
    raise exception 'Telefone inválido.';
  end if;

  select s.name, s.price_cents, s.duration_minutes
  into v_service_name, v_price, v_duration
  from public.luence_services s
  where s.id = p_service_id and s.active = true;

  if v_service_name is null then
    raise exception 'Serviço inválido.';
  end if;

  if p_booking_date is null or p_booking_time is null then raise exception 'Data e horário são obrigatórios.'; end if;

  if p_booking_date < v_now_local::date or p_booking_date > v_now_local::date + 30 then
    raise exception 'Data inválida.';
  end if;

  if (p_booking_date + p_booking_time) <= v_now_local then
    raise exception 'Esse horário já passou.';
  end if;

  perform public.luence_expire_pending();

  v_lock_key := hashtextextended('luence|' || p_booking_date::text, 0);
  perform pg_advisory_xact_lock(v_lock_key);

  if public.luence_interval_has_conflict(p_booking_date, p_booking_time, v_duration) then
    raise exception 'Esse horário não está disponível.';
  end if;

  insert into public.luence_bookings (
    customer_name, customer_phone, service_id, service_name,
    service_amount_cents, duration_minutes, booking_date, booking_time,
    status, payment_status, expires_at, confirmed_at, admin_note
  )
  values (
    v_name, v_phone, p_service_id, v_service_name,
    v_price, v_duration, p_booking_date, p_booking_time,
    'confirmed', 'unpaid', null, now(),
    'Agendamento criado manualmente por ' || coalesce(auth.jwt() ->> 'email','admin')
  )
  returning id into v_id;

  return v_id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.luence_membership_change_request(p_request_id uuid, p_booking_id uuid, p_kind text, p_date date DEFAULT NULL::date, p_time time without time zone DEFAULT NULL::time without time zone)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare cid uuid:=luence_membership_private.customer_id(); b public.luence_bookings%rowtype; old luence_membership_private.change_requests%rowtype; v uuid; local_now timestamp:=timezone('America/Sao_Paulo',now());
begin
 if p_request_id is null or p_kind is null or p_kind not in ('cancel','reschedule') then raise exception 'Solicitação inválida.';end if;
 perform pg_advisory_xact_lock(hashtextextended('luence-change|'||p_request_id::text,0));
 select * into old from luence_membership_private.change_requests where request_id=p_request_id;
 if found then if old.customer_id<>cid or old.booking_id<>p_booking_id or old.kind<>p_kind or old.requested_date is distinct from p_date or old.requested_time is distinct from p_time then raise exception 'Referência reutilizada.';end if;return old.id;end if;
 select b1.* into b from public.luence_bookings b1 join luence_membership_private.booking_links l on l.booking_id=b1.id where b1.id=p_booking_id and l.customer_id=cid for update of b1;
 if not found or b.status<>'confirmed' or b.booking_date+b.booking_time<=local_now then raise exception 'Atendimento confirmado indisponível para alteração.' using errcode='42501';end if;
 if p_kind='cancel' and (p_date is not null or p_time is not null) then raise exception 'Solicitação inválida.';end if;
 if p_kind='reschedule' and (p_date is null or p_time is null or p_date+p_time<=local_now or p_date>local_now::date+30 or not luence_membership_private.schedule12_allowed(p_date,p_time,b.duration_minutes) or extract(minute from p_time) not in (0,30) or extract(second from p_time)<>0 or (p_date=b.booking_date and p_time=b.booking_time)) then raise exception 'Horário inválido para reagendamento.';end if;
 if exists(select 1 from luence_membership_private.change_requests where booking_id=b.id and status='pending') then raise exception 'Já existe uma solicitação pendente.';end if;
 insert into luence_membership_private.change_requests(request_id,booking_id,customer_id,kind,original_date,original_time,requested_date,requested_time) values(p_request_id,b.id,cid,p_kind,b.booking_date,b.booking_time,p_date,p_time) returning id into v;return v;
end;$function$
;
CREATE OR REPLACE FUNCTION public.luence_membership_admin_decide_change(p_id uuid, p_approve boolean, p_note text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare q luence_membership_private.change_requests%rowtype; b public.luence_bookings%rowtype; l luence_membership_private.booking_links%rowtype; c luence_membership_private.contracts%rowtype; n text:=btrim(coalesce(p_note,'')); local_now timestamp:=timezone('America/Sao_Paulo',now()); start_ts timestamp; end_ts timestamp; decision text;
begin
 perform luence_membership_private.require_admin();
 if p_approve is null or char_length(n) not between 5 and 250 then raise exception 'Informe o motivo da decisão.';end if;
 decision:=case when p_approve then 'approved' else 'declined' end;
 select * into q from luence_membership_private.change_requests where id=p_id for update;
 if not found then raise exception 'Solicitação inexistente.';end if;
 if q.status<>'pending' then if q.status=decision and q.decision_note=n then return true;end if;raise exception 'Solicitação já decidida.';end if;
 if p_approve then
  if q.kind='reschedule' then
   perform pg_advisory_xact_lock(hashtextextended('luence|'||least(q.original_date,q.requested_date)::text,0));
   if q.original_date<>q.requested_date then perform pg_advisory_xact_lock(hashtextextended('luence|'||greatest(q.original_date,q.requested_date)::text,0));end if;
  end if;
  select * into b from public.luence_bookings where id=q.booking_id for update;
  if not found or b.status<>'confirmed' or b.booking_date<>q.original_date or b.booking_time<>q.original_time or b.booking_date+b.booking_time<=local_now then raise exception 'Atendimento confirmado indisponível para alteração.';end if;
  select * into l from luence_membership_private.booking_links where booking_id=b.id and customer_id=q.customer_id for update;
  if not found then raise exception 'Atendimento confirmado indisponível para alteração.';end if;
  if b.payment_status='paid' and l.contract_id is null then raise exception 'Atendimento já pago. Resolva o financeiro antes da alteração.';end if;
  if q.kind='cancel' then perform public.luence_admin_cancel_booking(b.id);
  else
   start_ts:=q.requested_date+q.requested_time;end_ts:=start_ts+make_interval(mins=>b.duration_minutes);
   if start_ts<=local_now or q.requested_date>local_now::date+30 or not luence_membership_private.schedule12_allowed(q.requested_date,q.requested_time,b.duration_minutes) then raise exception 'Horário inválido para reagendamento.';end if;
   if exists(select 1 from public.luence_bookings x where x.id<>b.id and (x.status in ('confirmed','completed') or (x.status='pending' and x.expires_at>now())) and x.booking_date+x.booking_time<end_ts and x.booking_date+x.booking_time+make_interval(mins=>x.duration_minutes)>start_ts) or exists(select 1 from public.luence_blocked_slots z where z.booking_date+z.booking_time<end_ts and z.booking_date+z.booking_time+interval '30 minutes'>start_ts) then raise exception 'Esse horário não está mais disponível.';end if;
   if l.contract_id is not null then
    select * into c from luence_membership_private.contracts where id=l.contract_id for update;
    if not found or c.status<>'active' or l.state<>'reserved' or q.requested_date<c.start_date or q.requested_date>=c.end_date then raise exception 'Contrato fora da validade.';end if;
   end if;
   update public.luence_bookings set booking_date=q.requested_date,booking_time=q.requested_time,updated_at=now() where id=b.id;
  end if;
 end if;
 update luence_membership_private.change_requests set status=decision,decision_note=n,decided_by=auth.uid(),decided_at=now() where id=q.id;return true;
end;$function$
;
CREATE OR REPLACE FUNCTION public.luence_membership_available(p_service_id text,p_date date)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN PERFORM luence_membership_private.customer_id(); RETURN public.luence_schedule12_availability(p_service_id,p_date,p_date)->'days'->0->'slots'; END; $$;
CREATE OR REPLACE FUNCTION public.luence_get_unavailable_slots(p_service_id text,p_start_date date,p_end_date date)
RETURNS TABLE(booking_date date,booking_time time,slot_status text) LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE result jsonb;
BEGIN
 result:=public.luence_schedule12_availability(p_service_id,p_start_date,p_end_date);
 RETURN QUERY SELECT (d->>'date')::date,t::time,'unavailable'::text FROM jsonb_array_elements(result->'days') d CROSS JOIN generate_series(timestamp '2000-01-01 00:00',timestamp '2000-01-01 23:30',interval '30 minutes') t WHERE NOT (d->'slots' ? to_char(t,'HH24:MI')) ORDER BY 1,2;
END; $$;
CREATE OR REPLACE FUNCTION public.luence_admin_unblock_slot(p_block_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not public.luence_is_admin() then
    raise exception 'Acesso não autorizado.';
  end if;

  perform pg_advisory_xact_lock(hashtextextended('luence|' || (select booking_date from public.luence_blocked_slots where id=p_block_id)::text,0));
  delete from public.luence_blocked_slots where id = p_block_id;

  if not found then
    raise exception 'Bloqueio não encontrado.';
  end if;
end;
$function$
;
