
create schema luence_membership_private;
revoke all on schema luence_membership_private from public, anon, authenticated;
create table luence_membership_private.customers (
 id uuid primary key default gen_random_uuid(), user_id uuid unique references auth.users(id) on delete set null,
 name text not null check(char_length(btrim(name)) between 2 and 80),
 phone text not null check(phone ~ '^[0-9]{10,11}$'), created_at timestamptz not null default now()
);
create table luence_membership_private.plans (
 id uuid primary key default gen_random_uuid(), name text not null check(char_length(btrim(name)) between 2 and 100),
 description text not null default '' check(char_length(description)<=2000), price_cents integer not null check(price_cents>0),
 validity_days integer not null check(validity_days between 1 and 730), published boolean not null default false,
 active boolean not null default true, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table luence_membership_private.plan_services (
 plan_id uuid not null references luence_membership_private.plans(id), service_id text not null references public.luence_services(id),
 quantity integer not null check(quantity between 1 and 100), primary key(plan_id,service_id)
);
create table luence_membership_private.contracts (
 id uuid primary key default gen_random_uuid(), request_id uuid not null unique, customer_id uuid not null references luence_membership_private.customers(id),
 plan_id uuid not null references luence_membership_private.plans(id), plan_name text not null, description text not null,
 price_cents integer not null check(price_cents>0), start_date date not null, end_date date not null check(end_date>start_date),
 status text not null default 'awaiting_payment' check(status in ('awaiting_payment','active','cancelled')),
 created_by uuid references auth.users(id) on delete set null, created_at timestamptz not null default now()
);
create index luence_membership_contract_customer_idx on luence_membership_private.contracts(customer_id);
create table luence_membership_private.contract_services (
 contract_id uuid not null references luence_membership_private.contracts(id), service_id text not null references public.luence_services(id),
 service_name text not null, quantity integer not null check(quantity between 1 and 100), primary key(contract_id,service_id)
);
create table luence_membership_private.payments (
 id uuid primary key default gen_random_uuid(), request_id uuid not null unique,
 contract_id uuid not null references luence_membership_private.contracts(id), amount_cents integer not null check(amount_cents>0),
 method text not null check(method in ('cash','pix','debit','credit')), received_on date not null,
 actor uuid references auth.users(id) on delete set null, created_at timestamptz not null default now()
);
create index luence_membership_payment_contract_idx on luence_membership_private.payments(contract_id);
create table luence_membership_private.movements (
 id uuid primary key default gen_random_uuid(), request_id uuid not null unique,
 contract_id uuid not null, service_id text not null, quantity integer not null check(quantity>0),
 kind text not null check(kind in ('grant','redeem','reverse')), original_id uuid unique references luence_membership_private.movements(id),
 reason text, actor uuid references auth.users(id) on delete set null, created_at timestamptz not null default now(),
 foreign key(contract_id,service_id) references luence_membership_private.contract_services(contract_id,service_id),
 check((kind='reverse')=(original_id is not null))
);
create unique index luence_membership_grant_once_idx on luence_membership_private.movements(contract_id,service_id) where kind='grant';
create index luence_membership_movement_contract_idx on luence_membership_private.movements(contract_id,service_id);
create table luence_membership_private.requests (
 id uuid primary key default gen_random_uuid(), customer_id uuid not null references luence_membership_private.customers(id),
 plan_id uuid not null references luence_membership_private.plans(id), status text not null default 'pending' check(status in ('pending','handled','cancelled')),
 created_at timestamptz not null default now()
);
create unique index luence_membership_pending_request_idx on luence_membership_private.requests(customer_id,plan_id) where status='pending';
alter table luence_membership_private.customers enable row level security;
revoke all on luence_membership_private.customers from public, anon, authenticated;
alter table luence_membership_private.plans enable row level security;
revoke all on luence_membership_private.plans from public, anon, authenticated;
alter table luence_membership_private.plan_services enable row level security;
revoke all on luence_membership_private.plan_services from public, anon, authenticated;
alter table luence_membership_private.contracts enable row level security;
revoke all on luence_membership_private.contracts from public, anon, authenticated;
alter table luence_membership_private.contract_services enable row level security;
revoke all on luence_membership_private.contract_services from public, anon, authenticated;
alter table luence_membership_private.payments enable row level security;
revoke all on luence_membership_private.payments from public, anon, authenticated;
alter table luence_membership_private.movements enable row level security;
revoke all on luence_membership_private.movements from public, anon, authenticated;
alter table luence_membership_private.requests enable row level security;
revoke all on luence_membership_private.requests from public, anon, authenticated;
create function luence_membership_private.require_admin() returns void language plpgsql security invoker set search_path='' as $$
begin
 if auth.uid() is null or not coalesce(public.luence_is_admin(),false) then raise exception 'Acesso administrativo obrigatório.' using errcode='42501'; end if;
end; $$;
create function luence_membership_private.customer_id() returns uuid language plpgsql stable security invoker set search_path='' as $$
declare v uuid;
begin
 if auth.uid() is null then raise exception 'Entre na sua conta.' using errcode='42501'; end if;
 select c.id into v from luence_membership_private.customers c where c.user_id=auth.uid();
 if v is null then raise exception 'Complete seu cadastro.' using errcode='42501'; end if;
 return v;
end; $$;
create function luence_membership_private.balance(p_contract uuid,p_service text) returns bigint language sql stable security invoker set search_path='' as $$
 select coalesce(sum(case kind when 'redeem' then -quantity else quantity end),0) from luence_membership_private.movements where contract_id=p_contract and service_id=p_service;
$$;
create function luence_membership_private.plan_json(p_id uuid) returns jsonb language sql stable security invoker set search_path='' as $$
 select to_jsonb(p)||jsonb_build_object('services',coalesce((select jsonb_agg(jsonb_build_object('service_id',s.service_id,'name',v.name,'quantity',s.quantity) order by v.name) from luence_membership_private.plan_services s join public.luence_services v on v.id=s.service_id where s.plan_id=p.id),'[]'::jsonb)) from luence_membership_private.plans p where p.id=p_id;
$$;
create function luence_membership_private.contract_json(p_id uuid) returns jsonb language sql stable security invoker set search_path='' as $$
 select to_jsonb(c)||jsonb_build_object('paid_cents',coalesce((select sum(amount_cents) from luence_membership_private.payments where contract_id=c.id),0),'services',coalesce((select jsonb_agg(jsonb_build_object('service_id',s.service_id,'name',s.service_name,'quantity',s.quantity,'available',case when c.status='active' and timezone('America/Sao_Paulo',now())::date>=c.start_date and timezone('America/Sao_Paulo',now())::date<c.end_date then luence_membership_private.balance(c.id,s.service_id) else 0 end,'used',coalesce((select sum(case m.kind when 'redeem' then m.quantity when 'reverse' then -m.quantity else 0 end) from luence_membership_private.movements m where m.contract_id=c.id and m.service_id=s.service_id),0),'reserved',0) order by s.service_name) from luence_membership_private.contract_services s where s.contract_id=c.id),'[]'::jsonb)) from luence_membership_private.contracts c where c.id=p_id;
$$;
create function public.luence_membership_register_profile(p_name text,p_phone text) returns uuid language plpgsql security definer set search_path='' as $$
declare v uuid; n text:=btrim(coalesce(p_name,'')); p text:=regexp_replace(coalesce(p_phone,''),'[^0-9]','','g');
begin
 if auth.uid() is null or not exists(select 1 from auth.users u where u.id=auth.uid() and u.email_confirmed_at is not null) then raise exception 'Confirme seu e-mail antes de continuar.' using errcode='42501'; end if;
 if length(p) in (12,13) and left(p,2)='55' then p:=substr(p,3); end if;
 if char_length(n) not between 2 and 80 or p !~ '^[0-9]{10,11}$' then raise exception 'Nome ou WhatsApp inválido.'; end if;
 insert into luence_membership_private.customers(user_id,name,phone) values(auth.uid(),n,p) on conflict(user_id) do update set name=excluded.name,phone=excluded.phone returning id into v;
 return v;
end; $$;
create function public.luence_membership_public_plans() returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(luence_membership_private.plan_json(p.id) order by p.created_at),'[]'::jsonb) from luence_membership_private.plans p where p.active and p.published and exists(select 1 from luence_membership_private.plan_services s where s.plan_id=p.id) and not exists(select 1 from luence_membership_private.plan_services s join public.luence_services v on v.id=s.service_id where s.plan_id=p.id and not v.active);
$$;
create function public.luence_membership_me() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare v uuid;
begin
 if auth.uid() is null then raise exception 'Entre na sua conta.' using errcode='42501'; end if;
 select id into v from luence_membership_private.customers where user_id=auth.uid();
 return jsonb_build_object('profile',(select jsonb_build_object('id',c.id,'name',c.name,'phone',c.phone) from luence_membership_private.customers c where c.id=v),'contracts',coalesce((select jsonb_agg(luence_membership_private.contract_json(c.id) order by c.created_at desc) from luence_membership_private.contracts c where c.customer_id=v),'[]'::jsonb),'payments',coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'contract_id',p.contract_id,'amount_cents',p.amount_cents,'method',p.method,'received_on',p.received_on) order by p.created_at desc) from luence_membership_private.payments p join luence_membership_private.contracts c on c.id=p.contract_id where c.customer_id=v),'[]'::jsonb));
end; $$;
create function public.luence_membership_request(p_plan_id uuid) returns uuid language plpgsql security definer set search_path='' as $$
declare v uuid; cid uuid:=luence_membership_private.customer_id();
begin
 if not exists(select 1 from luence_membership_private.plans p where p.id=p_plan_id and p.active and p.published) then raise exception 'Plano indisponível.'; end if;
 insert into luence_membership_private.requests(customer_id,plan_id) values(cid,p_plan_id) on conflict(customer_id,plan_id) where status='pending' do update set status='pending' returning id into v; return v;
end; $$;
create function public.luence_membership_admin_save_plan(p_id uuid,p_name text,p_description text,p_price_cents integer,p_days integer,p_services jsonb,p_published boolean,p_active boolean) returns uuid language plpgsql security definer set search_path='' as $$
declare v uuid; s record;
begin
 perform luence_membership_private.require_admin();
 if jsonb_typeof(p_services) is distinct from 'array' or jsonb_array_length(p_services) not between 1 and 50 then raise exception 'Selecione pelo menos um serviço.'; end if;
 if exists(select 1 from jsonb_to_recordset(p_services) as x(service_id text,quantity int) left join public.luence_services a on a.id=x.service_id and a.active where a.id is null or x.quantity is null or x.quantity not between 1 and 100) then raise exception 'Serviço ou quantidade inválida.'; end if;
 if p_id is null then
  insert into luence_membership_private.plans(name,description,price_cents,validity_days,published,active) values(btrim(p_name),coalesce(p_description,''),p_price_cents,p_days,p_published,p_active) returning id into v;
 else
  update luence_membership_private.plans set name=btrim(p_name),description=coalesce(p_description,''),price_cents=p_price_cents,validity_days=p_days,published=p_published,active=p_active,updated_at=now() where id=p_id returning id into v;
  if v is null then raise exception 'Plano inexistente.'; end if;
  delete from luence_membership_private.plan_services where plan_id=v;
 end if;
 insert into luence_membership_private.plan_services(plan_id,service_id,quantity) select v,x.service_id,x.quantity from jsonb_to_recordset(p_services) as x(service_id text,quantity int);
 return v;
end; $$;
create function public.luence_membership_admin_assign(p_request_id uuid,p_customer_id uuid,p_plan_id uuid,p_start_date date) returns uuid language plpgsql security definer set search_path='' as $$
declare v uuid; p luence_membership_private.plans%rowtype; existing luence_membership_private.contracts%rowtype;
begin
 perform luence_membership_private.require_admin();
 if p_request_id is null or p_start_date is null then raise exception 'Data e referência obrigatórias.'; end if;
 perform pg_advisory_xact_lock(hashtextextended('luence-membership-assign|'||p_request_id::text,0));
 select * into existing from luence_membership_private.contracts where request_id=p_request_id;
 if found then
  if existing.customer_id<>p_customer_id or existing.plan_id<>p_plan_id or existing.start_date<>p_start_date then raise exception 'Referência reutilizada com dados diferentes.'; end if; return existing.id;
 end if;
 select * into p from luence_membership_private.plans where id=p_plan_id and active for share;
 if not found then raise exception 'Plano indisponível.'; end if;
 if not exists(select 1 from luence_membership_private.plan_services where plan_id=p.id) then raise exception 'Plano sem serviços.'; end if;
 insert into luence_membership_private.contracts(request_id,customer_id,plan_id,plan_name,description,price_cents,start_date,end_date,created_by) values(p_request_id,p_customer_id,p.id,p.name,p.description,p.price_cents,p_start_date,p_start_date+p.validity_days,auth.uid()) returning id into v;
 insert into luence_membership_private.contract_services(contract_id,service_id,service_name,quantity) select v,s.service_id,a.name,s.quantity from luence_membership_private.plan_services s join public.luence_services a on a.id=s.service_id where s.plan_id=p.id;
 update luence_membership_private.requests set status='handled' where customer_id=p_customer_id and plan_id=p_plan_id and status='pending';
 return v;
end; $$;
create function public.luence_membership_admin_pay(p_request_id uuid,p_contract_id uuid,p_amount_cents integer,p_method text,p_received_on date) returns uuid language plpgsql security definer set search_path='' as $$
declare c luence_membership_private.contracts%rowtype; old luence_membership_private.payments%rowtype; v uuid; paid bigint;
begin
 perform luence_membership_private.require_admin();
 if p_request_id is null or p_amount_cents is null or p_amount_cents<=0 or p_received_on is null or p_received_on>timezone('America/Sao_Paulo',now())::date then raise exception 'Pagamento inválido.'; end if;
 perform pg_advisory_xact_lock(hashtextextended('luence-membership-pay|'||p_request_id::text,0));
 select * into old from luence_membership_private.payments where request_id=p_request_id;
 if found then
  if old.contract_id<>p_contract_id or old.amount_cents<>p_amount_cents or old.method is distinct from p_method or old.received_on<>p_received_on then raise exception 'Referência reutilizada com dados diferentes.'; end if; return old.id;
 end if;
 select * into c from luence_membership_private.contracts where id=p_contract_id for update;
 if not found or c.status<>'awaiting_payment' then raise exception 'Contrato não aceita novos pagamentos.'; end if;
 select coalesce(sum(amount_cents),0) into paid from luence_membership_private.payments where contract_id=c.id;
 if paid+p_amount_cents>c.price_cents then raise exception 'Valor superior ao saldo devedor.'; end if;
 insert into luence_membership_private.payments(request_id,contract_id,amount_cents,method,received_on,actor) values(p_request_id,c.id,p_amount_cents,p_method,p_received_on,auth.uid()) returning id into v;
 if paid+p_amount_cents=c.price_cents then
  update luence_membership_private.contracts set status='active' where id=c.id;
  insert into luence_membership_private.movements(request_id,contract_id,service_id,quantity,kind,actor) select gen_random_uuid(),s.contract_id,s.service_id,s.quantity,'grant',auth.uid() from luence_membership_private.contract_services s where s.contract_id=c.id;
 end if; return v;
end; $$;
create function public.luence_membership_admin_redeem(p_request_id uuid,p_contract_id uuid,p_service_id text,p_reason text) returns uuid language plpgsql security definer set search_path='' as $$
declare c luence_membership_private.contracts%rowtype; m luence_membership_private.movements%rowtype; v uuid; today date:=timezone('America/Sao_Paulo',now())::date;
begin
 perform luence_membership_private.require_admin();
 if p_request_id is null or char_length(btrim(coalesce(p_reason,''))) not between 3 and 250 then raise exception 'Informe o motivo do lançamento.'; end if;
 perform pg_advisory_xact_lock(hashtextextended('luence-membership-move|'||p_request_id::text,0));
 select * into m from luence_membership_private.movements where request_id=p_request_id;
 if found then
  if m.contract_id<>p_contract_id or m.service_id<>p_service_id or m.kind<>'redeem' or m.reason is distinct from btrim(p_reason) then raise exception 'Referência reutilizada.'; end if; return m.id;
 end if;
 select * into c from luence_membership_private.contracts where id=p_contract_id for update;
 if not found or c.status<>'active' or today<c.start_date or today>=c.end_date then raise exception 'Contrato fora da validade.'; end if;
 if luence_membership_private.balance(c.id,p_service_id)<1 then raise exception 'Crédito indisponível.'; end if;
 insert into luence_membership_private.movements(request_id,contract_id,service_id,quantity,kind,reason,actor) values(p_request_id,c.id,p_service_id,1,'redeem',btrim(p_reason),auth.uid()) returning id into v; return v;
end; $$;
create function public.luence_membership_admin_reverse(p_request_id uuid,p_movement_id uuid,p_reason text) returns uuid language plpgsql security definer set search_path='' as $$
declare m luence_membership_private.movements%rowtype; old luence_membership_private.movements%rowtype; v uuid;
begin
 perform luence_membership_private.require_admin();
 if p_request_id is null or char_length(btrim(coalesce(p_reason,''))) not between 5 and 250 then raise exception 'Justificativa obrigatória.'; end if;
 perform pg_advisory_xact_lock(hashtextextended('luence-membership-move|'||p_request_id::text,0));
 select * into old from luence_membership_private.movements where request_id=p_request_id;
 if found then if old.original_id is distinct from p_movement_id or old.kind<>'reverse' or old.reason is distinct from btrim(p_reason) then raise exception 'Referência reutilizada.'; end if; return old.id; end if;
 select * into m from luence_membership_private.movements where id=p_movement_id and kind='redeem';
 if not found then raise exception 'Utilização inexistente.'; end if;
 perform 1 from luence_membership_private.contracts where id=m.contract_id for update;
 if exists(select 1 from luence_membership_private.movements where original_id=m.id) then raise exception 'Utilização já corrigida.'; end if;
 insert into luence_membership_private.movements(request_id,contract_id,service_id,quantity,kind,original_id,reason,actor) values(p_request_id,m.contract_id,m.service_id,m.quantity,'reverse',m.id,btrim(p_reason),auth.uid()) returning id into v; return v;
end; $$;
create function public.luence_membership_admin_data(p_page integer default 1,p_search text default '') returns jsonb language plpgsql stable security definer set search_path='' as $$
declare term text:=left(btrim(coalesce(p_search,'')),100); pg integer:=greatest(1,least(coalesce(p_page,1),10000));
begin
 perform luence_membership_private.require_admin();
 return jsonb_build_object('plans',coalesce((select jsonb_agg(luence_membership_private.plan_json(p.id) order by p.created_at desc) from luence_membership_private.plans p),'[]'::jsonb),
 'customers',coalesce((select jsonb_agg(to_jsonb(c) order by c.name) from (select id,name,phone from luence_membership_private.customers where term='' or name ilike '%'||term||'%' or phone ilike '%'||term||'%' order by name limit 100) c),'[]'::jsonb),
 'contracts',coalesce((select jsonb_agg(luence_membership_private.contract_json(c.id)||jsonb_build_object('customer_name',c.name) order by c.created_at desc) from (select m.id,m.created_at,u.name from luence_membership_private.contracts m join luence_membership_private.customers u on u.id=m.customer_id where term='' or u.name ilike '%'||term||'%' or u.phone ilike '%'||term||'%' or m.plan_name ilike '%'||term||'%' order by m.created_at desc limit 30 offset (pg-1)*30) c),'[]'::jsonb),
 'requests',coalesce((select jsonb_agg(to_jsonb(q) order by q.created_at desc) from (select r.id,r.customer_id,r.plan_id,r.created_at,c.name as customer_name,p.name as plan_name from luence_membership_private.requests r join luence_membership_private.customers c on c.id=r.customer_id join luence_membership_private.plans p on p.id=r.plan_id where r.status='pending' order by r.created_at desc limit 100) q),'[]'::jsonb),
 'received_cents',coalesce((select sum(amount_cents) from luence_membership_private.payments),0));
end; $$;
create function public.luence_membership_admin_history(p_contract_id uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin perform luence_membership_private.require_admin(); return jsonb_build_object('movements',coalesce((select jsonb_agg(to_jsonb(m) order by m.created_at desc) from luence_membership_private.movements m where m.contract_id=p_contract_id),'[]'::jsonb),'payments',coalesce((select jsonb_agg(to_jsonb(p) order by p.created_at desc) from luence_membership_private.payments p where p.contract_id=p_contract_id),'[]'::jsonb)); end; $$;
revoke all on all functions in schema luence_membership_private from public,anon,authenticated;
revoke all on function public.luence_membership_register_profile(text,text) from public,anon,authenticated;
grant execute on function public.luence_membership_register_profile(text,text) to authenticated;
revoke all on function public.luence_membership_public_plans() from public,anon,authenticated;
grant execute on function public.luence_membership_public_plans() to anon,authenticated;
revoke all on function public.luence_membership_me() from public,anon,authenticated;
grant execute on function public.luence_membership_me() to authenticated;
revoke all on function public.luence_membership_request(uuid) from public,anon,authenticated;
grant execute on function public.luence_membership_request(uuid) to authenticated;
revoke all on function public.luence_membership_admin_save_plan(uuid,text,text,integer,integer,jsonb,boolean,boolean) from public,anon,authenticated;
grant execute on function public.luence_membership_admin_save_plan(uuid,text,text,integer,integer,jsonb,boolean,boolean) to authenticated;
revoke all on function public.luence_membership_admin_assign(uuid,uuid,uuid,date) from public,anon,authenticated;
grant execute on function public.luence_membership_admin_assign(uuid,uuid,uuid,date) to authenticated;
revoke all on function public.luence_membership_admin_pay(uuid,uuid,integer,text,date) from public,anon,authenticated;
grant execute on function public.luence_membership_admin_pay(uuid,uuid,integer,text,date) to authenticated;
revoke all on function public.luence_membership_admin_redeem(uuid,uuid,text,text) from public,anon,authenticated;
grant execute on function public.luence_membership_admin_redeem(uuid,uuid,text,text) to authenticated;
revoke all on function public.luence_membership_admin_reverse(uuid,uuid,text) from public,anon,authenticated;
grant execute on function public.luence_membership_admin_reverse(uuid,uuid,text) to authenticated;
revoke all on function public.luence_membership_admin_data(integer,text) from public,anon,authenticated;
grant execute on function public.luence_membership_admin_data(integer,text) to authenticated;
revoke all on function public.luence_membership_admin_history(uuid) from public,anon,authenticated;
grant execute on function public.luence_membership_admin_history(uuid) to authenticated;
