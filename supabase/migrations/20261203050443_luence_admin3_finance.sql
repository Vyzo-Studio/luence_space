
create schema luence_admin_private;
revoke all on schema luence_admin_private from public,anon,authenticated;
create table luence_admin_private.receipt_batches(
 id uuid primary key default gen_random_uuid(), request_id uuid not null unique,
 booking_id uuid not null references public.luence_bookings(id), effective_date date not null,
 parts jsonb not null, cash_received_cents integer not null check(cash_received_cents>=0),
 change_cents integer not null check(change_cents>=0), reason text not null,
 actor uuid references auth.users(id) on delete set null, created_at timestamptz not null default now()
);
create index luence_receipt_booking_idx on luence_admin_private.receipt_batches(booking_id);
create table luence_admin_private.receipt_parts(
 batch_id uuid not null references luence_admin_private.receipt_batches(id),
 method text not null check(method in ('cash','pix','debit','credit')),
 amount_cents integer not null check(amount_cents>0),primary key(batch_id,method)
);
create table luence_admin_private.expenses(
 id uuid primary key default gen_random_uuid(), request_id uuid not null unique,
 category text not null check(char_length(btrim(category)) between 2 and 80),
 description text not null check(char_length(btrim(description)) between 3 and 250),
 amount_cents integer not null check(amount_cents>0),method text not null check(method in ('cash','pix','debit','credit')),
 effective_date date not null,actor uuid references auth.users(id) on delete set null,created_at timestamptz not null default now()
);
create index luence_expense_date_idx on luence_admin_private.expenses(effective_date);
create table luence_admin_private.cash_sessions(
 id uuid primary key default gen_random_uuid(), business_date date not null unique,opening_cents integer not null check(opening_cents>=0),
 opening_note text not null,opened_by uuid references auth.users(id) on delete set null,opened_at timestamptz not null default now(),
 closed_at timestamptz,closed_by uuid references auth.users(id) on delete set null,counted_cents integer check(counted_cents>=0),
 closing_note text,closing_snapshot jsonb,
 check((closed_at is null)=(closing_snapshot is null)),check((closed_at is null)=(counted_cents is null))
);
create unique index luence_cash_one_open_idx on luence_admin_private.cash_sessions((true)) where closed_at is null;
create table luence_admin_private.cash_movements(
 id uuid primary key default gen_random_uuid(),request_id uuid not null unique,session_id uuid not null references luence_admin_private.cash_sessions(id),
 kind text not null check(kind in ('addition','withdrawal')),amount_cents integer not null check(amount_cents>0),
 reason text not null check(char_length(btrim(reason)) between 5 and 250),actor uuid references auth.users(id) on delete set null,created_at timestamptz not null default now()
);
create index luence_cash_movement_session_idx on luence_admin_private.cash_movements(session_id);
create table luence_admin_private.audit_events(
 id bigint generated always as identity primary key,action text not null,target_id text not null,
 previous jsonb,updated jsonb,actor uuid references auth.users(id) on delete set null,created_at timestamptz not null default now()
);
alter table luence_admin_private.receipt_batches enable row level security;
revoke all on luence_admin_private.receipt_batches from public,anon,authenticated;
alter table luence_admin_private.receipt_parts enable row level security;
revoke all on luence_admin_private.receipt_parts from public,anon,authenticated;
alter table luence_admin_private.expenses enable row level security;
revoke all on luence_admin_private.expenses from public,anon,authenticated;
alter table luence_admin_private.cash_sessions enable row level security;
revoke all on luence_admin_private.cash_sessions from public,anon,authenticated;
alter table luence_admin_private.cash_movements enable row level security;
revoke all on luence_admin_private.cash_movements from public,anon,authenticated;
alter table luence_admin_private.audit_events enable row level security;
revoke all on luence_admin_private.audit_events from public,anon,authenticated;
create function luence_admin_private.lock_day(p_day date) returns void language sql set search_path='' as $$
 select pg_advisory_xact_lock(hashtextextended('luence-finance|'||p_day::text,0));
$$;
create function luence_admin_private.audit(p_action text,p_id text,p_previous jsonb,p_updated jsonb) returns void language sql set search_path='' as $$
 insert into luence_admin_private.audit_events(action,target_id,previous,updated,actor) values(p_action,p_id,p_previous,p_updated,auth.uid());
$$;
create view luence_admin_private.receipts with (security_invoker=true) as
 select 'booking'::text as source,b.booking_id as target_id,b.id as operation_id,b.effective_date,p.method,p.amount_cents,b.created_at
 from luence_admin_private.receipt_batches b join luence_admin_private.receipt_parts p on p.batch_id=b.id
 union all
 select 'legacy_booking',b.id,b.id,timezone('America/Sao_Paulo',b.paid_at)::date,b.payment_method,b.service_amount_cents,b.paid_at
 from public.luence_bookings b where b.payment_status='paid' and b.service_amount_cents>0 and b.paid_at is not null and b.payment_method is not null
 and not exists(select 1 from luence_admin_private.receipt_batches x where x.booking_id=b.id)
 union all
 select 'membership',p.contract_id,p.id,p.received_on,p.method,p.amount_cents,p.created_at from luence_membership_private.payments p;
revoke all on luence_admin_private.receipts from public,anon,authenticated;
create function luence_admin_private.legacy_payment_lock() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_op='UPDATE' and old.paid_at is not null and (new.paid_at is distinct from old.paid_at or new.payment_status is distinct from old.payment_status or new.service_amount_cents is distinct from old.service_amount_cents or new.payment_method is distinct from old.payment_method) then
  perform luence_admin_private.lock_day(timezone('America/Sao_Paulo',old.paid_at)::date);
 end if;
 if new.paid_at is not null then perform luence_admin_private.lock_day(timezone('America/Sao_Paulo',new.paid_at)::date);end if;
 return new;
end; $$;
create trigger luence_admin3_legacy_receipt_lock before insert or update of paid_at,payment_status,service_amount_cents,payment_method on public.luence_bookings for each row execute function luence_admin_private.legacy_payment_lock();
create function luence_admin_private.membership_payment_lock() returns trigger language plpgsql security definer set search_path='' as $$
begin perform luence_admin_private.lock_day(new.received_on);return new;end; $$;
create trigger luence_admin3_membership_receipt_lock before insert on luence_membership_private.payments for each row execute function luence_admin_private.membership_payment_lock();
create function public.luence_admin3_access() returns boolean language sql stable security definer set search_path='' as $$
 select auth.uid() is not null and coalesce(public.luence_is_admin(),false);
$$;
create function public.luence_admin3_checkout(p_request uuid,p_booking uuid,p_parts jsonb,p_cash_received integer,p_date date,p_reason text) returns jsonb language plpgsql security definer set search_path='' as $$
declare b public.luence_bookings%rowtype;old luence_admin_private.receipt_batches%rowtype;total bigint;cash bigint;paid bigint;batch uuid;canonical jsonb; today date:=timezone('America/Sao_Paulo',now())::date;
begin
 perform luence_membership_private.require_admin();
 if p_request is null or p_booking is null or p_date is null or p_date>today or p_cash_received is null or p_cash_received<0 or char_length(btrim(coalesce(p_reason,''))) not between 5 and 250 then raise exception 'Dados de recebimento inválidos.';end if;
 if jsonb_typeof(p_parts) is distinct from 'array' or jsonb_array_length(p_parts)>4 then raise exception 'Distribuição inválida.';end if;
 if exists(select 1 from jsonb_to_recordset(p_parts) as x(method text,amount_cents int) where method is null or method not in ('cash','pix','debit','credit') or amount_cents is null or amount_cents<=0) then raise exception 'Distribuição inválida.';end if;
 if (select count(distinct method) from jsonb_to_recordset(p_parts) as x(method text,amount_cents int))<>jsonb_array_length(p_parts) then raise exception 'Meios de pagamento duplicados.';end if;
 select coalesce(jsonb_agg(to_jsonb(x) order by method),'[]'::jsonb),coalesce(sum(amount_cents),0),coalesce(sum(amount_cents) filter(where method='cash'),0) into canonical,total,cash from jsonb_to_recordset(p_parts) as x(method text,amount_cents int);
 if (cash=0 and p_cash_received<>0) or p_cash_received<cash then raise exception 'Dinheiro recebido incompatível com a distribuição.';end if;
 perform pg_advisory_xact_lock(hashtextextended('luence-checkout|'||p_request::text,0));
 select * into old from luence_admin_private.receipt_batches where request_id=p_request;
 if found then
  if old.booking_id<>p_booking or old.effective_date<>p_date or old.parts<>canonical or old.cash_received_cents<>p_cash_received or old.reason<>btrim(p_reason) then raise exception 'Referência reutilizada.';end if;
  return jsonb_build_object('id',old.id,'change_cents',old.change_cents,'duplicate',true);
 end if;
 select * into b from public.luence_bookings where id=p_booking for update;
 if not found or b.status not in ('confirmed','completed') or b.payment_status in ('paid','refunded') then raise exception 'Atendimento não aceita recebimentos.';end if;
 if exists(select 1 from luence_membership_private.booking_links l where l.booking_id=b.id and l.contract_id is not null) then raise exception 'Atendimento coberto por plano: utilize a conclusão por crédito.';end if;
 if b.booking_date>today or p_date<b.booking_date then raise exception 'Data de atendimento ou recebimento inválida.';end if;
 select coalesce(sum(p.amount_cents),0) into paid from luence_admin_private.receipt_batches x join luence_admin_private.receipt_parts p on p.batch_id=x.id where x.booking_id=b.id;
 if paid+total>b.service_amount_cents or (total=0 and b.status='completed') then raise exception 'Valor superior ao saldo ou operação vazia.';end if;
 perform luence_admin_private.lock_day(p_date);
 insert into luence_admin_private.receipt_batches(request_id,booking_id,effective_date,parts,cash_received_cents,change_cents,reason,actor) values(p_request,b.id,p_date,canonical,p_cash_received,p_cash_received-cash,btrim(p_reason),auth.uid()) returning id into batch;
 insert into luence_admin_private.receipt_parts(batch_id,method,amount_cents) select batch,method,amount_cents from jsonb_to_recordset(canonical) as x(method text,amount_cents int);
 update public.luence_bookings set status='completed',completed_at=coalesce(completed_at,now()),expires_at=null,
 payment_status=case when paid+total=b.service_amount_cents then 'paid' else 'unpaid' end,
 payment_method=null,paid_at=null,updated_at=now() where id=b.id;
 perform luence_admin_private.audit('checkout',batch::text,jsonb_build_object('previous_paid_cents',paid),jsonb_build_object('booking_id',b.id,'received_cents',total,'effective_date',p_date,'change_cents',p_cash_received-cash,'reason',btrim(p_reason)));
 return jsonb_build_object('id',batch,'change_cents',p_cash_received-cash,'balance_cents',b.service_amount_cents-paid-total,'duplicate',false);
end; $$;
create function public.luence_admin3_appointments(p_start date,p_end date) returns jsonb language plpgsql security definer set search_path='' as $$
begin
 perform luence_membership_private.require_admin();
 if p_start is null or p_end is null or p_end<p_start or p_end-p_start>31 then raise exception 'Período inválido.';end if;
 perform public.luence_expire_pending();
 return coalesce((select jsonb_agg(to_jsonb(q) order by q.booking_date,q.booking_time) from (
 select b.id,b.customer_name,b.service_name,b.booking_date,b.booking_time,b.duration_minutes,b.status,b.payment_status,b.service_amount_cents,b.expires_at,
 (select c.plan_name from luence_membership_private.booking_links l join luence_membership_private.contracts c on c.id=l.contract_id where l.booking_id=b.id) as plan_name,
 case when b.payment_status='paid' then b.service_amount_cents else coalesce((select sum(p.amount_cents) from luence_admin_private.receipt_batches x join luence_admin_private.receipt_parts p on p.batch_id=x.id where x.booking_id=b.id),0) end as paid_cents
 from public.luence_bookings b where b.booking_date between p_start and p_end
 ) q),'[]'::jsonb);
end; $$;
create function public.luence_admin3_expense(p_request uuid,p_category text,p_description text,p_amount integer,p_method text,p_date date) returns uuid language plpgsql security definer set search_path='' as $$
declare old luence_admin_private.expenses%rowtype;v uuid;
begin
 perform luence_membership_private.require_admin();
 if p_request is null or p_date is null or p_date>timezone('America/Sao_Paulo',now())::date then raise exception 'Despesa inválida.';end if;
 perform pg_advisory_xact_lock(hashtextextended('luence-expense|'||p_request::text,0));
 select * into old from luence_admin_private.expenses where request_id=p_request;
 if found then
  if old.category is distinct from btrim(p_category) or old.description is distinct from btrim(p_description) or old.amount_cents is distinct from p_amount or old.method is distinct from p_method or old.effective_date is distinct from p_date then raise exception 'Referência reutilizada.';end if;return old.id;
 end if;
 perform luence_admin_private.lock_day(p_date);
 insert into luence_admin_private.expenses(request_id,category,description,amount_cents,method,effective_date,actor) values(p_request,btrim(p_category),btrim(p_description),p_amount,p_method,p_date,auth.uid()) returning id into v;
 perform luence_admin_private.audit('expense',v::text,null,jsonb_build_object('amount_cents',p_amount,'effective_date',p_date));return v;
end; $$;
create function luence_admin_private.cash_json(p_day date) returns jsonb language plpgsql stable set search_path='' as $$
declare s luence_admin_private.cash_sessions%rowtype;rc bigint;elec bigint;expenses bigint;additions bigint;withdrawals bigint;expected bigint;
begin
 select * into s from luence_admin_private.cash_sessions where business_date=p_day;
 select coalesce(sum(amount_cents) filter(where method='cash'),0),coalesce(sum(amount_cents) filter(where method<>'cash'),0) into rc,elec from luence_admin_private.receipts where effective_date=p_day;
 select coalesce(sum(amount_cents),0) into expenses from luence_admin_private.expenses where effective_date=p_day and method='cash';
 select coalesce(sum(amount_cents) filter(where kind='addition'),0),coalesce(sum(amount_cents) filter(where kind='withdrawal'),0) into additions,withdrawals from luence_admin_private.cash_movements where session_id=s.id;
 expected:=coalesce(s.opening_cents,0)+rc+additions-withdrawals-expenses;
 return jsonb_build_object('session',case when s.id is null then null else to_jsonb(s) end,'cash_receipts_cents',rc,'electronic_receipts_cents',elec,'cash_expenses_cents',expenses,'additions_cents',additions,'withdrawals_cents',withdrawals,'expected_cents',case when s.id is null then null else expected end,'post_close_adjustment_cents',case when s.closed_at is not null then expected-(s.closing_snapshot->>'expected_cents')::bigint else 0 end);
end; $$;
create function public.luence_admin3_cash(p_day date) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin perform luence_membership_private.require_admin();if p_day is null then raise exception 'Data inválida.';end if;return luence_admin_private.cash_json(p_day);end; $$;
create function public.luence_admin3_open_cash(p_initial integer,p_note text) returns uuid language plpgsql security definer set search_path='' as $$
declare d date:=timezone('America/Sao_Paulo',now())::date;v uuid;
begin
 perform luence_membership_private.require_admin();
 if p_initial is null or p_initial<0 or char_length(coalesce(p_note,''))>250 then raise exception 'Abertura inválida.';end if;
 perform luence_admin_private.lock_day(d);
 insert into luence_admin_private.cash_sessions(business_date,opening_cents,opening_note,opened_by) values(d,p_initial,coalesce(p_note,''),auth.uid()) returning id into v;
 perform luence_admin_private.audit('cash_open',v::text,null,jsonb_build_object('opening_cents',p_initial));return v;
end; $$;
create function public.luence_admin3_cash_move(p_request uuid,p_session uuid,p_kind text,p_amount integer,p_reason text) returns uuid language plpgsql security definer set search_path='' as $$
declare s luence_admin_private.cash_sessions%rowtype;old luence_admin_private.cash_movements%rowtype;v uuid;
begin
 perform luence_membership_private.require_admin();
 if p_request is null then raise exception 'Referência obrigatória.';end if;
 perform pg_advisory_xact_lock(hashtextextended('luence-cash-move|'||p_request::text,0));
 select * into old from luence_admin_private.cash_movements where request_id=p_request;
 if found then if old.session_id is distinct from p_session or old.kind is distinct from p_kind or old.amount_cents is distinct from p_amount or old.reason is distinct from btrim(p_reason) then raise exception 'Referência reutilizada.';end if;return old.id;end if;
 select * into s from luence_admin_private.cash_sessions where id=p_session;
 if not found then raise exception 'Caixa inexistente.';end if;
 perform luence_admin_private.lock_day(s.business_date);
 select * into s from luence_admin_private.cash_sessions where id=p_session for update;
 if s.closed_at is not null or s.business_date<>timezone('America/Sao_Paulo',now())::date then raise exception 'Caixa não está aberto hoje.';end if;
 insert into luence_admin_private.cash_movements(request_id,session_id,kind,amount_cents,reason,actor) values(p_request,s.id,p_kind,p_amount,btrim(p_reason),auth.uid()) returning id into v;
 perform luence_admin_private.audit('cash_move',v::text,null,jsonb_build_object('kind',p_kind,'amount_cents',p_amount,'reason',btrim(p_reason)));return v;
end; $$;
create function public.luence_admin3_close_cash(p_session uuid,p_counted integer,p_note text) returns jsonb language plpgsql security definer set search_path='' as $$
declare s luence_admin_private.cash_sessions%rowtype; snap jsonb;
begin
 perform luence_membership_private.require_admin();
 if p_counted is null or p_counted<0 or char_length(btrim(coalesce(p_note,''))) not between 5 and 250 then raise exception 'Informe contagem e observação.';end if;
 select * into s from luence_admin_private.cash_sessions where id=p_session;
 if not found then raise exception 'Caixa inexistente.';end if;
 perform luence_admin_private.lock_day(s.business_date);
 select * into s from luence_admin_private.cash_sessions where id=p_session for update;
 if s.closed_at is not null then raise exception 'Caixa já fechado.';end if;
 snap:=luence_admin_private.cash_json(s.business_date)-'session';
 snap:=snap||jsonb_build_object('counted_cents',p_counted,'difference_cents',p_counted-(snap->>'expected_cents')::bigint);
 update luence_admin_private.cash_sessions set closed_at=now(),closed_by=auth.uid(),counted_cents=p_counted,closing_note=btrim(p_note),closing_snapshot=snap where id=s.id;
 perform luence_admin_private.audit('cash_close',s.id::text,null,snap);return snap;
end; $$;
create function public.luence_admin3_report(p_start date,p_end date) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform luence_membership_private.require_admin();
 if p_start is null or p_end is null or p_end<p_start or p_end-p_start>366 then raise exception 'Período inválido.';end if;
 return jsonb_build_object('receipts_cents',coalesce((select sum(amount_cents) from luence_admin_private.receipts where effective_date between p_start and p_end),0),
 'expenses_cents',coalesce((select sum(amount_cents) from luence_admin_private.expenses where effective_date between p_start and p_end),0),
 'paid_appointments',(select count(distinct target_id) from luence_admin_private.receipts where source in ('booking','legacy_booking') and effective_date between p_start and p_end),
 'receipt_parts',(select count(*) from luence_admin_private.receipts where effective_date between p_start and p_end),
 'membership_cents',coalesce((select sum(amount_cents) from luence_admin_private.receipts where source='membership' and effective_date between p_start and p_end),0),
 'by_method',coalesce((select jsonb_agg(to_jsonb(x) order by method) from (select method,sum(amount_cents) as cents from luence_admin_private.receipts where effective_date between p_start and p_end group by method) x),'[]'::jsonb),
 'daily',coalesce((select jsonb_agg(to_jsonb(x) order by business_day) from (select d::date as business_day,coalesce((select sum(amount_cents) from luence_admin_private.receipts where effective_date=d::date),0) as receipts,coalesce((select sum(amount_cents) from luence_admin_private.expenses where effective_date=d::date),0) as expenses from generate_series(p_start::timestamp,p_end::timestamp,interval '1 day') d) x),'[]'::jsonb),
 'expenses',coalesce((select jsonb_agg(to_jsonb(x) order by effective_date desc,created_at desc) from (select id,category,description,amount_cents,method,effective_date,created_at from luence_admin_private.expenses where effective_date between p_start and p_end order by effective_date desc,created_at desc limit 100) x),'[]'::jsonb),
 'receipt_rows',coalesce((select jsonb_agg(to_jsonb(x) order by effective_date desc,created_at desc) from (select source,target_id,operation_id,effective_date,method,amount_cents,created_at from luence_admin_private.receipts where effective_date between p_start and p_end order by effective_date desc,created_at desc limit 100) x),'[]'::jsonb));
end; $$;
create function public.luence_admin3_audit(p_before bigint default null) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin perform luence_membership_private.require_admin();return coalesce((select jsonb_agg(to_jsonb(x) order by id desc) from (select id,action,target_id,previous,updated,created_at from luence_admin_private.audit_events where p_before is null or id<p_before order by id desc limit 50) x),'[]'::jsonb);end; $$;
revoke all on all functions in schema luence_admin_private from public,anon,authenticated;
revoke all on function public.luence_admin3_access() from public,anon,authenticated;
grant execute on function public.luence_admin3_access() to authenticated;
revoke all on function public.luence_admin3_checkout(uuid,uuid,jsonb,integer,date,text) from public,anon,authenticated;
grant execute on function public.luence_admin3_checkout(uuid,uuid,jsonb,integer,date,text) to authenticated;
revoke all on function public.luence_admin3_appointments(date,date) from public,anon,authenticated;
grant execute on function public.luence_admin3_appointments(date,date) to authenticated;
revoke all on function public.luence_admin3_expense(uuid,text,text,integer,text,date) from public,anon,authenticated;
grant execute on function public.luence_admin3_expense(uuid,text,text,integer,text,date) to authenticated;
revoke all on function public.luence_admin3_cash(date) from public,anon,authenticated;
grant execute on function public.luence_admin3_cash(date) to authenticated;
revoke all on function public.luence_admin3_open_cash(integer,text) from public,anon,authenticated;
grant execute on function public.luence_admin3_open_cash(integer,text) to authenticated;
revoke all on function public.luence_admin3_cash_move(uuid,uuid,text,integer,text) from public,anon,authenticated;
grant execute on function public.luence_admin3_cash_move(uuid,uuid,text,integer,text) to authenticated;
revoke all on function public.luence_admin3_close_cash(uuid,integer,text) from public,anon,authenticated;
grant execute on function public.luence_admin3_close_cash(uuid,integer,text) to authenticated;
revoke all on function public.luence_admin3_report(date,date) from public,anon,authenticated;
grant execute on function public.luence_admin3_report(date,date) to authenticated;
revoke all on function public.luence_admin3_audit(bigint) from public,anon,authenticated;
grant execute on function public.luence_admin3_audit(bigint) to authenticated;
