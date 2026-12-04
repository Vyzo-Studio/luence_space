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

  if not public.luence_is_open_day(p_booking_date) then
    raise exception 'A Luence Space não atende nesta data.';
  end if;

  if p_booking_time < time '08:00'
     or extract(minute from p_booking_time) not in (0,30)
     or extract(second from p_booking_time) <> 0
     or p_booking_time + make_interval(mins => v_duration) > time '18:00' then
    raise exception 'Horário inválido para este serviço.';
  end if;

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

  delete from public.luence_blocked_slots where id = p_block_id;

  if not found then
    raise exception 'Bloqueio não encontrado.';
  end if;
end;
$function$
;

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

  if not public.luence_is_open_day(p_booking_date) then
    raise exception 'A Luence Space não atende nesta data.';
  end if;

  if p_booking_time < time '08:00'
     or extract(minute from p_booking_time) not in (0,30)
     or extract(second from p_booking_time) <> 0
     or p_booking_time + make_interval(mins => v_duration) > time '18:00' then
    raise exception 'Horário inválido para este serviço.';
  end if;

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
   if start_ts<=local_now or q.requested_date>local_now::date+30 or not public.luence_is_open_day(q.requested_date) or q.requested_time<time '08:00' or end_ts>q.requested_date+time '18:00' then raise exception 'Horário inválido para reagendamento.';end if;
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

CREATE OR REPLACE FUNCTION public.luence_membership_available(p_service_id text, p_date date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare d integer; n timestamp:=timezone('America/Sao_Paulo',now());
begin
 perform luence_membership_private.customer_id();
 select duration_minutes into d from public.luence_services where id=p_service_id and active;
 if d is null or p_date is null or p_date<n::date or p_date>n::date+30 then raise exception 'Serviço ou data inválida.'; end if;
 if not public.luence_is_open_day(p_date) then return '[]'::jsonb; end if;
 perform public.luence_expire_pending();
 return coalesce((select jsonb_agg(to_char(t,'HH24:MI') order by t) from generate_series(p_date+time '08:00',p_date+time '18:00'-make_interval(mins=>d),interval '30 minutes') t where t>n and not public.luence_interval_has_conflict(p_date,t::time,d)),'[]'::jsonb);
end; $function$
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
 if p_kind='reschedule' and (p_date is null or p_time is null or p_date+p_time<=local_now or p_date>local_now::date+30 or not public.luence_is_open_day(p_date) or p_time<time '08:00' or p_date+p_time+make_interval(mins=>b.duration_minutes)>p_date+time '18:00' or extract(minute from p_time) not in (0,30) or extract(second from p_time)<>0 or (p_date=b.booking_date and p_time=b.booking_time)) then raise exception 'Horário inválido para reagendamento.';end if;
 if exists(select 1 from luence_membership_private.change_requests where booking_id=b.id and status='pending') then raise exception 'Já existe uma solicitação pendente.';end if;
 insert into luence_membership_private.change_requests(request_id,booking_id,customer_id,kind,original_date,original_time,requested_date,requested_time) values(p_request_id,b.id,cid,p_kind,b.booking_date,b.booking_time,p_date,p_time) returning id into v;return v;
end;$function$
;
