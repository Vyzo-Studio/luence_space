create or replace function luence_membership_private.customer_id() returns uuid language plpgsql stable set search_path='' as $$
declare v uuid; k text;
begin
 k:=luence_membership_private.require_verified_identity();
 select c.id into v from luence_membership_private.customers c where c.user_id=auth.uid() and (k='email' or exists(select 1 from auth.users a where a.id=auth.uid() and luence_membership_private.normalize_br_phone(a.phone)='+55'||c.phone));
 if v is null then raise exception 'Complete seu cadastro.' using errcode='42501';end if;return v;
end;$$;
create table luence_membership_private.change_requests(
 id uuid primary key default gen_random_uuid(), request_id uuid not null unique,
 booking_id uuid not null references luence_membership_private.booking_links(booking_id), customer_id uuid not null references luence_membership_private.customers(id),
 kind text not null check(kind in ('cancel','reschedule')), original_date date not null, original_time time not null, requested_date date, requested_time time,
 status text not null default 'pending' check(status in ('pending','approved','declined')), decision_note text, decided_by uuid references auth.users(id),
 created_at timestamptz not null default now(), decided_at timestamptz,
 check((kind='cancel' and requested_date is null and requested_time is null) or (kind='reschedule' and requested_date is not null and requested_time is not null)));
create unique index luence_change_request_one_pending on luence_membership_private.change_requests(booking_id) where status='pending';
alter table luence_membership_private.change_requests enable row level security;
revoke all on luence_membership_private.change_requests from public,anon,authenticated;
create function public.luence_membership_change_request(p_request_id uuid,p_booking_id uuid,p_kind text,p_date date default null,p_time time default null) returns uuid
language plpgsql security definer set search_path='' as $$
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
end;$$;
create function public.luence_membership_admin_change_requests() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin perform luence_membership_private.require_admin();
 return coalesce((select jsonb_agg(to_jsonb(q) order by q.created_at desc) from (select x.id,x.booking_id,x.kind,x.original_date,x.original_time,x.requested_date,x.requested_time,x.status,x.created_at,x.decision_note,c.name as customer_name,b.service_name,b.status as booking_status from luence_membership_private.change_requests x join luence_membership_private.customers c on c.id=x.customer_id join public.luence_bookings b on b.id=x.booking_id order by (x.status='pending') desc,x.created_at desc limit 100) q),'[]'::jsonb);
end;$$;
create function public.luence_membership_admin_decide_change(p_id uuid,p_approve boolean,p_note text) returns boolean language plpgsql security definer set search_path='' as $$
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
end;$$;
create or replace function public.luence_membership_my_bookings() returns jsonb language plpgsql security definer set search_path='' as $$
declare cid uuid:=luence_membership_private.customer_id();
begin perform public.luence_expire_pending();
 return coalesce((select jsonb_agg(luence_membership_private.booking_json(l.booking_id)||jsonb_build_object('change_requests',coalesce((select jsonb_agg(to_jsonb(q) order by q.created_at desc) from (select id,kind,original_date,original_time,requested_date,requested_time,status,decision_note,created_at,decided_at from luence_membership_private.change_requests where booking_id=l.booking_id and customer_id=cid order by created_at desc limit 10) q),'[]'::jsonb)) order by b.booking_date desc,b.booking_time desc) from luence_membership_private.booking_links l join public.luence_bookings b on b.id=l.booking_id where l.customer_id=cid),'[]'::jsonb);
end;$$;
revoke all on function public.luence_membership_change_request(uuid,uuid,text,date,time),public.luence_membership_admin_change_requests(),public.luence_membership_admin_decide_change(uuid,boolean,text) from public,anon;
grant execute on function public.luence_membership_change_request(uuid,uuid,text,date,time),public.luence_membership_admin_change_requests(),public.luence_membership_admin_decide_change(uuid,boolean,text) to authenticated;
