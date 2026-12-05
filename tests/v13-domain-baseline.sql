-- QA-only recovered Luence DDL from the two original migration records. All original service and administrator seed statements omitted. No production rows, credentials or contact values.

create table if not exists public.luence_admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.luence_services (
  id text primary key,
  name text not null unique,
  price_cents integer not null check (price_cents >= 0),
  duration_minutes integer not null check (duration_minutes > 0 and duration_minutes % 30 = 0),
  promotional boolean not null default false,
  promotional_label text,
  active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.luence_bookings (
  id uuid primary key default gen_random_uuid(),
  customer_name text not null check (char_length(trim(customer_name)) between 2 and 80),
  customer_phone text not null check (char_length(regexp_replace(customer_phone, '\D', '', 'g')) between 10 and 13),
  service_id text not null references public.luence_services(id),
  service_name text not null,
  service_amount_cents integer not null check (service_amount_cents >= 0),
  duration_minutes integer not null check (duration_minutes > 0 and duration_minutes % 30 = 0),
  booking_date date not null,
  booking_time time not null,
  status text not null default 'pending' check (status in ('pending','confirmed','rejected','cancelled','expired','completed')),
  payment_status text not null default 'unpaid' check (payment_status in ('unpaid','paid','refunded')),
  payment_method text check (payment_method is null or payment_method in ('cash','pix','debit','credit')),
  expires_at timestamptz,
  confirmed_at timestamptz,
  rejected_at timestamptz,
  cancelled_at timestamptz,
  completed_at timestamptz,
  paid_at timestamptz,
  admin_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (extract(minute from booking_time) in (0,30) and extract(second from booking_time) = 0)
);

create table if not exists public.luence_blocked_slots (
  id uuid primary key default gen_random_uuid(),
  booking_date date not null,
  booking_time time not null,
  reason text,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  unique (booking_date, booking_time),
  check (extract(minute from booking_time) in (0,30) and extract(second from booking_time) = 0)
);

alter table public.luence_admin_users enable row level security;
alter table public.luence_services enable row level security;
alter table public.luence_bookings enable row level security;
alter table public.luence_blocked_slots enable row level security;

revoke all on public.luence_admin_users from anon, authenticated;
revoke all on public.luence_services from anon, authenticated;
revoke all on public.luence_bookings from anon, authenticated;
revoke all on public.luence_blocked_slots from anon, authenticated;

create or replace function public.luence_is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.luence_admin_users a
    where a.user_id = auth.uid()
  );
$$;

create or replace function public.luence_is_open_day(p_date date)
returns boolean
language sql
immutable
set search_path = public
as $$
  select p_date is not null
    and mod((p_date - date '2026-10-03'), 2) = 0;
$$;

create or replace function public.luence_expire_pending()
returns void
language sql
security definer
set search_path = public
as $$
  update public.luence_bookings
  set status = 'expired',
      updated_at = now()
  where status = 'pending'
    and expires_at is not null
    and expires_at <= now();
$$;

create or replace function public.luence_interval_has_conflict(
  p_booking_date date,
  p_booking_time time,
  p_duration_minutes integer
)
returns boolean
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_start timestamp;
  v_end timestamp;
begin
  if p_booking_date is null or p_booking_time is null or p_duration_minutes is null or p_duration_minutes <= 0 then
    return true;
  end if;

  v_start := p_booking_date + p_booking_time;
  v_end := v_start + make_interval(mins => p_duration_minutes);

  return exists (
    select 1
    from public.luence_bookings b
    where (b.status = 'confirmed' or (b.status = 'pending' and b.expires_at > now()))
      and (b.booking_date + b.booking_time) < v_end
      and ((b.booking_date + b.booking_time) + make_interval(mins => b.duration_minutes)) > v_start
  ) or exists (
    select 1
    from public.luence_blocked_slots bs
    where (bs.booking_date + bs.booking_time) < v_end
      and (bs.booking_date + bs.booking_time + interval '30 minutes') > v_start
  );
end;
$$;

create or replace function public.luence_get_services()
returns table(
  id text,
  name text,
  price_cents integer,
  duration_minutes integer,
  promotional boolean,
  promotional_label text
)
language sql
stable
security definer
set search_path = public
as $$
  select s.id, s.name, s.price_cents, s.duration_minutes, s.promotional, s.promotional_label
  from public.luence_services s
  where s.active = true
  order by s.sort_order, s.name;
$$;

create or replace function public.luence_get_unavailable_slots(
  p_service_id text,
  p_start_date date,
  p_end_date date
)
returns table(
  booking_date date,
  booking_time time,
  slot_status text
)
language plpgsql
security definer
set search_path = public
as $$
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
$$;

create or replace function public.luence_create_booking_request(
  p_customer_name text,
  p_customer_phone text,
  p_service_id text,
  p_booking_date date,
  p_booking_time time
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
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
$$;

create or replace function public.luence_admin_list_bookings(p_booking_date date default null)
returns table(
  id uuid,
  customer_name text,
  customer_phone text,
  service_id text,
  service_name text,
  service_amount_cents integer,
  duration_minutes integer,
  booking_date date,
  booking_time time,
  status text,
  payment_status text,
  payment_method text,
  expires_at timestamptz,
  created_at timestamptz,
  admin_note text
)
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.luence_is_admin() then
    raise exception 'Acesso não autorizado.';
  end if;

  perform public.luence_expire_pending();

  return query
  select
    b.id, b.customer_name, b.customer_phone, b.service_id, b.service_name,
    b.service_amount_cents, b.duration_minutes, b.booking_date, b.booking_time,
    b.status, b.payment_status, b.payment_method, b.expires_at, b.created_at, b.admin_note
  from public.luence_bookings b
  where p_booking_date is null or b.booking_date = p_booking_date
  order by b.booking_date, b.booking_time, b.created_at;
end;
$$;

create or replace function public.luence_admin_list_active_pending_bookings()
returns table(
  id uuid,
  customer_name text,
  customer_phone text,
  service_name text,
  booking_date date,
  booking_time time,
  expires_at timestamptz,
  created_at timestamptz
)
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.luence_is_admin() then
    raise exception 'Acesso não autorizado.';
  end if;

  perform public.luence_expire_pending();

  return query
  select b.id, b.customer_name, b.customer_phone, b.service_name,
         b.booking_date, b.booking_time, b.expires_at, b.created_at
  from public.luence_bookings b
  where b.status = 'pending' and b.expires_at > now()
  order by b.created_at desc;
end;
$$;

create or replace function public.luence_admin_confirm_booking(p_booking_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.luence_is_admin() then
    raise exception 'Acesso não autorizado.';
  end if;

  update public.luence_bookings
  set status = 'confirmed',
      expires_at = null,
      confirmed_at = now(),
      updated_at = now()
  where id = p_booking_id
    and status = 'pending'
    and expires_at > now();

  if not found then
    raise exception 'Reserva não encontrada ou prazo de confirmação encerrado.';
  end if;
end;
$$;

create or replace function public.luence_admin_reject_booking(p_booking_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.luence_is_admin() then
    raise exception 'Acesso não autorizado.';
  end if;

  update public.luence_bookings
  set status = 'rejected',
      expires_at = null,
      rejected_at = now(),
      updated_at = now()
  where id = p_booking_id and status in ('pending','confirmed');

  if not found then
    raise exception 'Agendamento não pode ser recusado.';
  end if;
end;
$$;

create or replace function public.luence_admin_cancel_booking(p_booking_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.luence_is_admin() then
    raise exception 'Acesso não autorizado.';
  end if;

  update public.luence_bookings
  set status = 'cancelled',
      expires_at = null,
      cancelled_at = now(),
      updated_at = now()
  where id = p_booking_id and status in ('pending','confirmed');

  if not found then
    raise exception 'Agendamento não pode ser cancelado.';
  end if;
end;
$$;

create or replace function public.luence_admin_complete_booking(
  p_booking_id uuid,
  p_payment_method text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.luence_is_admin() then
    raise exception 'Acesso não autorizado.';
  end if;

  if p_payment_method not in ('cash','pix','debit','credit') then
    raise exception 'Forma de pagamento inválida.';
  end if;

  update public.luence_bookings
  set status = 'completed',
      payment_status = 'paid',
      payment_method = p_payment_method,
      paid_at = now(),
      completed_at = now(),
      expires_at = null,
      updated_at = now()
  where id = p_booking_id and status = 'confirmed';

  if not found then
    raise exception 'Agendamento não pode ser finalizado.';
  end if;
end;
$$;

create or replace function public.luence_admin_create_booking(
  p_customer_name text,
  p_customer_phone text,
  p_service_id text,
  p_booking_date date,
  p_booking_time time
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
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
$$;

create or replace function public.luence_admin_block_interval(
  p_booking_date date,
  p_start_time time,
  p_end_time time,
  p_reason text default null
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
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
$$;

create or replace function public.luence_admin_list_blocked_slots(p_booking_date date default null)
returns table(
  id uuid,
  booking_date date,
  booking_time time,
  reason text,
  created_at timestamptz
)
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.luence_is_admin() then
    raise exception 'Acesso não autorizado.';
  end if;

  return query
  select b.id, b.booking_date, b.booking_time, b.reason, b.created_at
  from public.luence_blocked_slots b
  where p_booking_date is null or b.booking_date = p_booking_date
  order by b.booking_date, b.booking_time;
end;
$$;

create or replace function public.luence_admin_unblock_slot(p_block_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.luence_is_admin() then
    raise exception 'Acesso não autorizado.';
  end if;

  delete from public.luence_blocked_slots where id = p_block_id;

  if not found then
    raise exception 'Bloqueio não encontrado.';
  end if;
end;
$$;

create or replace function public.luence_admin_dashboard_summary(p_booking_date date)
returns table(
  pending_count integer,
  confirmed_count integer,
  completed_count integer,
  received_cents bigint
)
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.luence_is_admin() then
    raise exception 'Acesso não autorizado.';
  end if;

  perform public.luence_expire_pending();

  return query
  select
    count(*) filter (where b.status = 'pending')::integer,
    count(*) filter (where b.status = 'confirmed')::integer,
    count(*) filter (where b.status = 'completed')::integer,
    coalesce(sum(b.service_amount_cents) filter (where b.status = 'completed' and b.payment_status = 'paid'), 0)::bigint
  from public.luence_bookings b
  where b.booking_date = p_booking_date;
end;
$$;

revoke all on function public.luence_is_admin() from public;
revoke all on function public.luence_expire_pending() from public;
revoke all on function public.luence_interval_has_conflict(date,time,integer) from public;
revoke all on function public.luence_is_open_day(date) from public;

grant execute on function public.luence_get_services() to anon, authenticated;
grant execute on function public.luence_get_unavailable_slots(text,date,date) to anon, authenticated;
grant execute on function public.luence_create_booking_request(text,text,text,date,time) to anon, authenticated;

grant execute on function public.luence_admin_list_bookings(date) to authenticated;
grant execute on function public.luence_admin_list_active_pending_bookings() to authenticated;
grant execute on function public.luence_admin_confirm_booking(uuid) to authenticated;
grant execute on function public.luence_admin_reject_booking(uuid) to authenticated;
grant execute on function public.luence_admin_cancel_booking(uuid) to authenticated;
grant execute on function public.luence_admin_complete_booking(uuid,text) to authenticated;
grant execute on function public.luence_admin_create_booking(text,text,text,date,time) to authenticated;
grant execute on function public.luence_admin_block_interval(date,time,time,text) to authenticated;
grant execute on function public.luence_admin_list_blocked_slots(date) to authenticated;
grant execute on function public.luence_admin_unblock_slot(uuid) to authenticated;
grant execute on function public.luence_admin_dashboard_summary(date) to authenticated;


create index if not exists luence_bookings_service_id_idx
  on public.luence_bookings(service_id);

create index if not exists luence_bookings_schedule_idx
  on public.luence_bookings(booking_date, booking_time, status);

create index if not exists luence_bookings_expires_at_idx
  on public.luence_bookings(expires_at)
  where status = 'pending';

create index if not exists luence_blocked_slots_created_by_idx
  on public.luence_blocked_slots(created_by);

revoke execute on function public.luence_admin_list_bookings(date) from public, anon;
revoke execute on function public.luence_admin_list_active_pending_bookings() from public, anon;
revoke execute on function public.luence_admin_confirm_booking(uuid) from public, anon;
revoke execute on function public.luence_admin_reject_booking(uuid) from public, anon;
revoke execute on function public.luence_admin_cancel_booking(uuid) from public, anon;
revoke execute on function public.luence_admin_complete_booking(uuid,text) from public, anon;
revoke execute on function public.luence_admin_create_booking(text,text,text,date,time) from public, anon;
revoke execute on function public.luence_admin_block_interval(date,time,time,text) from public, anon;
revoke execute on function public.luence_admin_list_blocked_slots(date) from public, anon;
revoke execute on function public.luence_admin_unblock_slot(uuid) from public, anon;
revoke execute on function public.luence_admin_dashboard_summary(date) from public, anon;

grant execute on function public.luence_admin_list_bookings(date) to authenticated;
grant execute on function public.luence_admin_list_active_pending_bookings() to authenticated;
grant execute on function public.luence_admin_confirm_booking(uuid) to authenticated;
grant execute on function public.luence_admin_reject_booking(uuid) to authenticated;
grant execute on function public.luence_admin_cancel_booking(uuid) to authenticated;
grant execute on function public.luence_admin_complete_booking(uuid,text) to authenticated;
grant execute on function public.luence_admin_create_booking(text,text,text,date,time) to authenticated;
grant execute on function public.luence_admin_block_interval(date,time,time,text) to authenticated;
grant execute on function public.luence_admin_list_blocked_slots(date) to authenticated;
grant execute on function public.luence_admin_unblock_slot(uuid) to authenticated;
grant execute on function public.luence_admin_dashboard_summary(date) to authenticated;

revoke execute on function public.luence_is_admin() from public, anon, authenticated;
revoke execute on function public.luence_expire_pending() from public, anon, authenticated;
revoke execute on function public.luence_interval_has_conflict(date,time,integer) from public, anon, authenticated;
revoke execute on function public.luence_is_open_day(date) from public, anon, authenticated;
