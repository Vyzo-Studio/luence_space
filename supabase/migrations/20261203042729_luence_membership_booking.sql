
create table luence_membership_private.booking_links (
 booking_id uuid primary key references public.luence_bookings(id),
 request_id uuid not null unique,
 customer_id uuid not null references luence_membership_private.customers(id),
 contract_id uuid references luence_membership_private.contracts(id),
 service_id text not null references public.luence_services(id),
 service_price_cents integer not null check(service_price_cents>=0),
 state text check(state in ('reserved','released','redeemed')),
 created_at timestamptz not null default now(),
 foreign key(contract_id,service_id) references luence_membership_private.contract_services(contract_id,service_id),
 check((contract_id is null)=(state is null))
);
create index luence_membership_booking_customer_idx on luence_membership_private.booking_links(customer_id);
create index luence_membership_booking_contract_idx on luence_membership_private.booking_links(contract_id,service_id) where contract_id is not null;
create table luence_membership_private.booking_events (
 id uuid primary key default gen_random_uuid(), booking_id uuid not null references luence_membership_private.booking_links(booking_id),
 event text not null check(event in ('reserve','release','redeem')), actor uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now(), unique(booking_id,event)
);
alter table luence_membership_private.booking_links enable row level security;
alter table luence_membership_private.booking_events enable row level security;
revoke all on luence_membership_private.booking_links,luence_membership_private.booking_events from public,anon,authenticated;
create function luence_membership_private.reserved(p_contract uuid,p_service text) returns bigint language sql stable security invoker set search_path='' as $$
 select count(*) from luence_membership_private.booking_links l join public.luence_bookings b on b.id=l.booking_id where l.contract_id=p_contract and l.service_id=p_service and l.state='reserved' and (b.status='confirmed' or (b.status='pending' and b.expires_at>now()));
$$;
create or replace function luence_membership_private.balance(p_contract uuid,p_service text) returns bigint language sql stable security invoker set search_path='' as $$
 select coalesce((select sum(case kind when 'redeem' then -quantity else quantity end) from luence_membership_private.movements where contract_id=p_contract and service_id=p_service),0)-luence_membership_private.reserved(p_contract,p_service);
$$;
create or replace function luence_membership_private.contract_json(p_id uuid) returns jsonb language sql stable security invoker set search_path='' as $$
 select to_jsonb(c)||jsonb_build_object('paid_cents',coalesce((select sum(amount_cents) from luence_membership_private.payments where contract_id=c.id),0),'services',coalesce((select jsonb_agg(jsonb_build_object('service_id',s.service_id,'name',s.service_name,'quantity',s.quantity,'available',case when c.status='active' and timezone('America/Sao_Paulo',now())::date<c.end_date then luence_membership_private.balance(c.id,s.service_id) else 0 end,'used',coalesce((select sum(case m.kind when 'redeem' then m.quantity when 'reverse' then -m.quantity else 0 end) from luence_membership_private.movements m where m.contract_id=c.id and m.service_id=s.service_id),0),'reserved',luence_membership_private.reserved(c.id,s.service_id)) order by s.service_name) from luence_membership_private.contract_services s where s.contract_id=c.id),'[]'::jsonb)) from luence_membership_private.contracts c where c.id=p_id;
$$;
create function luence_membership_private.on_booking_status() returns trigger language plpgsql security definer set search_path='' as $$
declare l luence_membership_private.booking_links%rowtype; c luence_membership_private.contracts%rowtype;
begin
 if new.status is not distinct from old.status then return new; end if;
 select * into l from luence_membership_private.booking_links where booking_id=old.id and contract_id is not null for update;
 if not found then return new; end if;
 if new.status in ('completed','cancelled','rejected','expired') then
  select * into c from luence_membership_private.contracts where id=l.contract_id for update;
  if l.state<>'reserved' then raise exception 'Reserva de crédito inválida.'; end if;
  if new.status='completed' then
   perform luence_membership_private.require_admin();
   if old.status<>'confirmed' or c.status<>'active' or old.booking_date<c.start_date or old.booking_date>=c.end_date then raise exception 'Crédito não elegível para conclusão.'; end if;
   update luence_membership_private.booking_links set state='redeemed' where booking_id=l.booking_id;
   insert into luence_membership_private.movements(request_id,contract_id,service_id,quantity,kind,reason,actor) values(l.booking_id,l.contract_id,l.service_id,1,'redeem','Atendimento do plano: '||l.booking_id,auth.uid());
   insert into luence_membership_private.booking_events(booking_id,event,actor) values(l.booking_id,'redeem',auth.uid());
   new.service_amount_cents:=0;new.payment_status:='paid';new.payment_method:=null;new.paid_at:=null;
  else
   update luence_membership_private.booking_links set state='released' where booking_id=l.booking_id;
   insert into luence_membership_private.booking_events(booking_id,event,actor) values(l.booking_id,'release',auth.uid());
  end if;
 end if;
 return new;
end; $$;
create trigger luence_membership_booking_status before update of status on public.luence_bookings for each row execute function luence_membership_private.on_booking_status();
create function luence_membership_private.booking_json(p_id uuid) returns jsonb language sql stable security invoker set search_path='' as $$
 select jsonb_build_object('id',b.id,'service_id',b.service_id,'service_name',b.service_name,'booking_date',b.booking_date,'booking_time',b.booking_time,'duration_minutes',b.duration_minutes,'status',case when b.status='pending' and b.expires_at<=now() then 'expired' else b.status end,'expires_at',b.expires_at,'service_amount_cents',b.service_amount_cents,'original_price_cents',l.service_price_cents,'payment_status',b.payment_status,'contract_id',l.contract_id,'plan_name',c.plan_name,'credit_state',case when b.status='pending' and b.expires_at<=now() then 'released' else l.state end) from public.luence_bookings b join luence_membership_private.booking_links l on l.booking_id=b.id left join luence_membership_private.contracts c on c.id=l.contract_id where b.id=p_id;
$$;
create function public.luence_membership_book(p_request_id uuid,p_contract_id uuid,p_service_id text,p_date date,p_time time) returns jsonb language plpgsql security definer set search_path='' as $$
declare cid uuid:=luence_membership_private.customer_id(); customer luence_membership_private.customers%rowtype; c luence_membership_private.contracts%rowtype; existing luence_membership_private.booking_links%rowtype; booking public.luence_bookings%rowtype; bid uuid;
begin
 if p_request_id is null or p_service_id is null or p_date is null or p_time is null then raise exception 'Serviço, data e horário obrigatórios.'; end if;
 perform pg_advisory_xact_lock(hashtextextended('luence-membership-book|'||p_request_id::text,0));
 select * into existing from luence_membership_private.booking_links where request_id=p_request_id;
 if found then
  select * into booking from public.luence_bookings where id=existing.booking_id;
  if existing.customer_id<>cid or existing.contract_id is distinct from p_contract_id or existing.service_id<>p_service_id or booking.booking_date<>p_date or booking.booking_time<>p_time then raise exception 'Referência reutilizada.'; end if;
  return luence_membership_private.booking_json(existing.booking_id);
 end if;
 if p_contract_id is not null and not exists(select 1 from luence_membership_private.contracts where id=p_contract_id and customer_id=cid) then raise exception 'Contrato indisponível.' using errcode='42501'; end if;
 select * into customer from luence_membership_private.customers where id=cid;
 bid:=public.luence_create_booking_request(customer.name,customer.phone,p_service_id,p_date,p_time);
 select * into booking from public.luence_bookings where id=bid;
 if p_contract_id is not null then
  select * into c from luence_membership_private.contracts where id=p_contract_id and customer_id=cid for update;
  if not found or c.status<>'active' or p_date<c.start_date or p_date>=c.end_date then raise exception 'Contrato fora da validade.'; end if;
  if luence_membership_private.balance(c.id,p_service_id)<1 then raise exception 'Crédito indisponível.'; end if;
 end if;
 insert into luence_membership_private.booking_links(booking_id,request_id,customer_id,contract_id,service_id,service_price_cents,state) values(bid,p_request_id,cid,p_contract_id,p_service_id,booking.service_amount_cents,case when p_contract_id is not null then 'reserved' end);
 if p_contract_id is not null then
  insert into luence_membership_private.booking_events(booking_id,event,actor) values(bid,'reserve',auth.uid());
  update public.luence_bookings set service_amount_cents=0 where id=bid;
 end if;
 return luence_membership_private.booking_json(bid);
end; $$;
create function public.luence_membership_available(p_service_id text,p_date date) returns jsonb language plpgsql security definer set search_path='' as $$
declare d integer; n timestamp:=timezone('America/Sao_Paulo',now());
begin
 perform luence_membership_private.customer_id();
 select duration_minutes into d from public.luence_services where id=p_service_id and active;
 if d is null or p_date is null or p_date<n::date or p_date>n::date+30 then raise exception 'Serviço ou data inválida.'; end if;
 if not public.luence_is_open_day(p_date) then return '[]'::jsonb; end if;
 perform public.luence_expire_pending();
 return coalesce((select jsonb_agg(to_char(t,'HH24:MI') order by t) from generate_series(p_date+time '08:00',p_date+time '18:00'-make_interval(mins=>d),interval '30 minutes') t where t>n and not public.luence_interval_has_conflict(p_date,t::time,d)),'[]'::jsonb);
end; $$;
create function public.luence_membership_my_bookings() returns jsonb language plpgsql security definer set search_path='' as $$
declare cid uuid:=luence_membership_private.customer_id();
begin
 perform public.luence_expire_pending();
 return coalesce((select jsonb_agg(luence_membership_private.booking_json(l.booking_id) order by b.booking_date desc,b.booking_time desc) from luence_membership_private.booking_links l join public.luence_bookings b on b.id=l.booking_id where l.customer_id=cid),'[]'::jsonb);
end; $$;
create function public.luence_membership_cancel_pending(p_booking_id uuid) returns boolean language plpgsql security definer set search_path='' as $$
declare cid uuid:=luence_membership_private.customer_id();
begin
 update public.luence_bookings b set status='cancelled',expires_at=null,cancelled_at=now(),updated_at=now() where b.id=p_booking_id and b.status='pending' and exists(select 1 from luence_membership_private.booking_links l where l.booking_id=b.id and l.customer_id=cid);
 if not found then raise exception 'Reserva pendente indisponível.'; end if;return true;
end; $$;
create function public.luence_membership_admin_booking_map(p_date date) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform luence_membership_private.require_admin();
 return coalesce((select jsonb_agg(jsonb_build_object('id',l.booking_id,'plan_name',c.plan_name,'credit_state',l.state)) from luence_membership_private.booking_links l join public.luence_bookings b on b.id=l.booking_id join luence_membership_private.contracts c on c.id=l.contract_id where b.booking_date=p_date),'[]'::jsonb);
end; $$;
create function public.luence_membership_admin_complete(p_booking_id uuid) returns boolean language plpgsql security definer set search_path='' as $$
begin
 perform luence_membership_private.require_admin();
 if exists(select 1 from luence_membership_private.booking_links l join public.luence_bookings b on b.id=l.booking_id where l.booking_id=p_booking_id and l.state='redeemed' and b.status='completed') then return true; end if;
 update public.luence_bookings b set status='completed',completed_at=now(),updated_at=now(),expires_at=null where b.id=p_booking_id and b.status='confirmed' and exists(select 1 from luence_membership_private.booking_links l where l.booking_id=b.id and l.state='reserved');
 if not found then raise exception 'Atendimento de plano indisponível.'; end if;return true;
end; $$;
revoke all on all functions in schema luence_membership_private from public,anon,authenticated;
revoke all on function public.luence_membership_book(uuid,uuid,text,date,time) from public,anon,authenticated;
grant execute on function public.luence_membership_book(uuid,uuid,text,date,time) to authenticated;
revoke all on function public.luence_membership_available(text,date) from public,anon,authenticated;
grant execute on function public.luence_membership_available(text,date) to authenticated;
revoke all on function public.luence_membership_my_bookings() from public,anon,authenticated;
grant execute on function public.luence_membership_my_bookings() to authenticated;
revoke all on function public.luence_membership_cancel_pending(uuid) from public,anon,authenticated;
grant execute on function public.luence_membership_cancel_pending(uuid) to authenticated;
revoke all on function public.luence_membership_admin_booking_map(date) from public,anon,authenticated;
grant execute on function public.luence_membership_admin_booking_map(date) to authenticated;
revoke all on function public.luence_membership_admin_complete(uuid) from public,anon,authenticated;
grant execute on function public.luence_membership_admin_complete(uuid) to authenticated;
