
alter table luence_membership_private.customers add column creation_request_id uuid unique;
alter table luence_membership_private.contracts add column renewed_from uuid unique references luence_membership_private.contracts(id);
create table luence_membership_private.customer_invites (
 id uuid primary key default gen_random_uuid(), customer_id uuid not null references luence_membership_private.customers(id),
 token_hash text not null unique, expires_at timestamptz not null, used_at timestamptz, revoked_at timestamptz,
 issued_by uuid references auth.users(id) on delete set null, created_at timestamptz not null default now()
);
create table luence_membership_private.contract_status_events (
 id uuid primary key default gen_random_uuid(), contract_id uuid not null references luence_membership_private.contracts(id),
 previous_status text not null, next_status text not null, reason text not null check(char_length(btrim(reason)) between 5 and 250),
 actor uuid references auth.users(id) on delete set null, created_at timestamptz not null default now()
);
create table luence_membership_private.account_link_events (
 id uuid primary key default gen_random_uuid(), customer_id uuid not null references luence_membership_private.customers(id),
 booking_id uuid references public.luence_bookings(id), event text not null check(event in ('invite_claimed','historical_booking_linked')),
 actor uuid references auth.users(id) on delete set null, reason text, created_at timestamptz not null default now()
);
alter table luence_membership_private.customer_invites enable row level security;
revoke all on luence_membership_private.customer_invites from public,anon,authenticated;
alter table luence_membership_private.contract_status_events enable row level security;
revoke all on luence_membership_private.contract_status_events from public,anon,authenticated;
alter table luence_membership_private.account_link_events enable row level security;
revoke all on luence_membership_private.account_link_events from public,anon,authenticated;
create function public.luence_membership_admin_create_customer(p_request_id uuid,p_name text,p_phone text) returns uuid language plpgsql security definer set search_path='' as $$
declare n text:=btrim(coalesce(p_name,''));p text:=regexp_replace(coalesce(p_phone,''),'[^0-9]','','g');v uuid;old luence_membership_private.customers%rowtype;
begin
 perform luence_membership_private.require_admin();
 if length(p) in (12,13) and left(p,2)='55' then p:=substr(p,3);end if;
 if p_request_id is null or char_length(n) not between 2 and 80 or p !~ '^[0-9]{10,11}$' then raise exception 'Nome ou WhatsApp inválido.';end if;
 perform pg_advisory_xact_lock(hashtextextended('luence-member-customer|'||p_request_id::text,0));
 select * into old from luence_membership_private.customers where creation_request_id=p_request_id;
 if found then if old.name<>n or old.phone<>p then raise exception 'Referência reutilizada.';end if;return old.id;end if;
 insert into luence_membership_private.customers(name,phone,creation_request_id) values(n,p,p_request_id) returning id into v;return v;
end; $$;
create function public.luence_membership_admin_invite(p_customer_id uuid) returns text language plpgsql security definer set search_path='' as $$
declare c luence_membership_private.customers%rowtype; token text:=replace(gen_random_uuid()::text,'-','')||replace(gen_random_uuid()::text,'-','');
begin
 perform luence_membership_private.require_admin();
 select * into c from luence_membership_private.customers where id=p_customer_id for update;
 if not found or c.user_id is not null then raise exception 'Cliente inexistente ou já vinculado.';end if;
 update luence_membership_private.customer_invites set revoked_at=now() where customer_id=c.id and used_at is null and revoked_at is null;
 insert into luence_membership_private.customer_invites(customer_id,token_hash,expires_at,issued_by) values(c.id,encode(sha256(convert_to(token,'UTF8')),'hex'),now()+interval '48 hours',auth.uid());
 return token;
end; $$;
create function public.luence_membership_claim_invite(p_token text) returns uuid language plpgsql security definer set search_path='' as $$
declare i luence_membership_private.customer_invites%rowtype; c luence_membership_private.customers%rowtype; u uuid:=auth.uid();
begin
 if u is null or not exists(select 1 from auth.users where id=u and email_confirmed_at is not null) then raise exception 'Confirme seu e-mail antes de continuar.' using errcode='42501';end if;
 if p_token is null or btrim(p_token)!~'^[a-f0-9]{64}$' then raise exception 'Convite inválido ou expirado.';end if;
 select * into i from luence_membership_private.customer_invites where token_hash=encode(sha256(convert_to(btrim(p_token),'UTF8')),'hex') for update;
 if not found or i.used_at is not null or i.revoked_at is not null or i.expires_at<=now() then raise exception 'Convite inválido ou expirado.';end if;
 if exists(select 1 from luence_membership_private.customers where user_id=u) then raise exception 'Esta conta já possui perfil. Solicite assistência da Luence.';end if;
 select * into c from luence_membership_private.customers where id=i.customer_id for update;
 if c.user_id is not null then raise exception 'Convite inválido ou expirado.';end if;
 update luence_membership_private.customers set user_id=u where id=c.id;
 update luence_membership_private.customer_invites set used_at=now() where id=i.id;
 insert into luence_membership_private.account_link_events(customer_id,event,actor) values(c.id,'invite_claimed',u);return c.id;
end; $$;
create function public.luence_membership_admin_link_booking(p_customer_id uuid,p_booking_id uuid,p_reason text) returns boolean language plpgsql security definer set search_path='' as $$
declare b public.luence_bookings%rowtype;
begin
 perform luence_membership_private.require_admin();
 if char_length(btrim(coalesce(p_reason,''))) not between 5 and 250 then raise exception 'Justificativa obrigatória.';end if;
 if not exists(select 1 from luence_membership_private.customers where id=p_customer_id) then raise exception 'Cliente inexistente.';end if;
 select * into b from public.luence_bookings where id=p_booking_id for update;
 if not found then raise exception 'Agendamento inexistente.';end if;
 if exists(select 1 from luence_membership_private.booking_links where booking_id=b.id) then raise exception 'Agendamento já vinculado.';end if;
 insert into luence_membership_private.booking_links(booking_id,request_id,customer_id,service_id,service_price_cents) values(b.id,gen_random_uuid(),p_customer_id,b.service_id,b.service_amount_cents);
 insert into luence_membership_private.account_link_events(customer_id,booking_id,event,actor,reason) values(p_customer_id,b.id,'historical_booking_linked',auth.uid(),btrim(p_reason));return true;
end; $$;
create function public.luence_membership_admin_set_cancelled(p_contract_id uuid,p_cancel boolean,p_reason text) returns boolean language plpgsql security definer set search_path='' as $$
declare c luence_membership_private.contracts%rowtype; v text;
begin
 perform luence_membership_private.require_admin();
 if p_cancel is null or char_length(btrim(coalesce(p_reason,''))) not between 5 and 250 then raise exception 'Justificativa obrigatória.';end if;
 select * into c from luence_membership_private.contracts where id=p_contract_id for update;
 if not found then raise exception 'Contrato indisponível.';end if;
 if p_cancel then
  if c.status='cancelled' then return true;end if;
  if exists(select 1 from luence_membership_private.booking_links l join public.luence_bookings b on b.id=l.booking_id where l.contract_id=c.id and l.state='reserved' and (b.status='confirmed' or (b.status='pending' and b.expires_at>now()))) then raise exception 'Resolva os agendamentos com créditos reservados antes de cancelar.';end if;
  v:='cancelled';
 else
  if c.status<>'cancelled' then return true;end if;
  select previous_status into v from luence_membership_private.contract_status_events where contract_id=c.id and next_status='cancelled' order by created_at desc,id desc limit 1;
  if v not in ('active','awaiting_payment') or v is null then raise exception 'Histórico de cancelamento indisponível.';end if;
 end if;
 update luence_membership_private.contracts set status=v where id=c.id;
 insert into luence_membership_private.contract_status_events(contract_id,previous_status,next_status,reason,actor) values(c.id,c.status,v,btrim(p_reason),auth.uid());return true;
end; $$;
create function public.luence_membership_admin_renew(p_request_id uuid,p_previous_id uuid,p_plan_id uuid,p_start_date date) returns uuid language plpgsql security definer set search_path='' as $$
declare old luence_membership_private.contracts%rowtype; v uuid; existing luence_membership_private.contracts%rowtype;
begin
 perform luence_membership_private.require_admin();
 if p_request_id is null or p_start_date is null then raise exception 'Data e referência obrigatórias.';end if;
 select * into old from luence_membership_private.contracts where id=p_previous_id for update;
 if not found or p_start_date<old.end_date then raise exception 'A renovação deve começar após o fim da validade anterior.';end if;
 select * into existing from luence_membership_private.contracts where renewed_from=old.id;
 if found then
  if existing.request_id=p_request_id and existing.plan_id=p_plan_id and existing.start_date=p_start_date then return existing.id;end if;
  raise exception 'Este contrato já possui renovação.';
 end if;
 v:=public.luence_membership_admin_assign(p_request_id,old.customer_id,p_plan_id,p_start_date);
 update luence_membership_private.contracts set renewed_from=old.id where id=v and renewed_from is null;
 if not found then raise exception 'Referência reutilizada.';end if;return v;
end; $$;
create function public.luence_membership_admin_receipts(p_date date) returns bigint language plpgsql stable security definer set search_path='' as $$
begin perform luence_membership_private.require_admin();return coalesce((select sum(amount_cents) from luence_membership_private.payments where received_on=p_date),0);end; $$;
create function public.luence_membership_admin_report(p_start date,p_end date) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform luence_membership_private.require_admin();
 if p_start is null or p_end is null or p_end<p_start or p_end-p_start>366 then raise exception 'Período inválido.';end if;
 return jsonb_build_object('received_cents',coalesce((select sum(amount_cents) from luence_membership_private.payments where received_on between p_start and p_end),0),
 'by_method',coalesce((select jsonb_agg(to_jsonb(x)) from (select method,sum(amount_cents) as amount_cents,count(*) as movements from luence_membership_private.payments where received_on between p_start and p_end group by method order by method) x),'[]'::jsonb),
 'new_contracts',(select count(*) from luence_membership_private.contracts where timezone('America/Sao_Paulo',created_at)::date between p_start and p_end),
 'renewals',(select count(*) from luence_membership_private.contracts where renewed_from is not null and timezone('America/Sao_Paulo',created_at)::date between p_start and p_end),
 'active_now',(select count(*) from luence_membership_private.contracts where status='active' and timezone('America/Sao_Paulo',now())::date>=start_date and timezone('America/Sao_Paulo',now())::date<end_date),
 'outstanding_cents',coalesce((select sum(c.price_cents-coalesce((select sum(amount_cents) from luence_membership_private.payments p where p.contract_id=c.id),0)) from luence_membership_private.contracts c where status='awaiting_payment'),0));
end; $$;
create or replace function public.luence_membership_admin_history(p_contract_id uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform luence_membership_private.require_admin();
 return jsonb_build_object('movements',coalesce((select jsonb_agg(to_jsonb(m) order by m.created_at desc) from luence_membership_private.movements m where m.contract_id=p_contract_id),'[]'::jsonb),'payments',coalesce((select jsonb_agg(to_jsonb(p) order by p.created_at desc) from luence_membership_private.payments p where p.contract_id=p_contract_id),'[]'::jsonb),'status_events',coalesce((select jsonb_agg(to_jsonb(e) order by e.created_at desc) from luence_membership_private.contract_status_events e where e.contract_id=p_contract_id),'[]'::jsonb),'booking_events',coalesce((select jsonb_agg(to_jsonb(e) order by e.created_at desc) from luence_membership_private.booking_events e join luence_membership_private.booking_links l on l.booking_id=e.booking_id where l.contract_id=p_contract_id),'[]'::jsonb));
end; $$;
revoke all on function public.luence_membership_admin_create_customer(uuid,text,text) from public,anon,authenticated;
grant execute on function public.luence_membership_admin_create_customer(uuid,text,text) to authenticated;
revoke all on function public.luence_membership_admin_invite(uuid) from public,anon,authenticated;
grant execute on function public.luence_membership_admin_invite(uuid) to authenticated;
revoke all on function public.luence_membership_claim_invite(text) from public,anon,authenticated;
grant execute on function public.luence_membership_claim_invite(text) to authenticated;
revoke all on function public.luence_membership_admin_link_booking(uuid,uuid,text) from public,anon,authenticated;
grant execute on function public.luence_membership_admin_link_booking(uuid,uuid,text) to authenticated;
revoke all on function public.luence_membership_admin_set_cancelled(uuid,boolean,text) from public,anon,authenticated;
grant execute on function public.luence_membership_admin_set_cancelled(uuid,boolean,text) to authenticated;
revoke all on function public.luence_membership_admin_renew(uuid,uuid,uuid,date) from public,anon,authenticated;
grant execute on function public.luence_membership_admin_renew(uuid,uuid,uuid,date) to authenticated;
revoke all on function public.luence_membership_admin_receipts(date) from public,anon,authenticated;
grant execute on function public.luence_membership_admin_receipts(date) to authenticated;
revoke all on function public.luence_membership_admin_report(date,date) from public,anon,authenticated;
grant execute on function public.luence_membership_admin_report(date,date) to authenticated;
