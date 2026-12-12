-- Additive protected operational extensions. Run after rebuild.sql.
begin;
create table public.ls_plan_templates (
 id uuid primary key default gen_random_uuid(), title text not null check(char_length(trim(title)) between 1 and 160),
 terms text not null default '', lines jsonb not null check(jsonb_typeof(lines)='array' and jsonb_array_length(lines) between 1 and 100),
 package_discount bigint not null check(package_discount>=0), created_by uuid not null references auth.users,
 active boolean not null default true, created_at timestamptz not null default now()
);
create table public.ls_suppliers (
 id uuid primary key default gen_random_uuid(), name text not null check(char_length(trim(name)) between 1 and 160),
 contact text not null default '' check(char_length(contact)<=250), note text not null default '' check(char_length(note)<=500),
 active boolean not null default true, created_at timestamptz not null default now()
);
create table public.ls_purchases (
 id uuid primary key default gen_random_uuid(), supplier_id uuid not null references public.ls_suppliers,
 material_id uuid not null references public.ls_materials, quantity numeric(14,3) not null check(quantity>0),
 amount_cents bigint not null check(amount_cents>0), expense_id uuid not null unique references public.ls_expenses,
 batch text not null default '', expires_on date, request_id uuid not null unique, created_at timestamptz not null default now()
);
create table public.ls_customer_settings (
 customer_id uuid primary key references public.ls_customers, shape text not null default '' check(shape in('','amendoada','quadrada','oval')),
 finish text not null default '' check(finish in('','natural','brilho','decorado')),
 notes text not null default '' check(char_length(notes)<=500), reminders boolean not null default false,
 updated_at timestamptz not null default now()
);
create table public.ls_privacy_requests (
 id uuid primary key default gen_random_uuid(), customer_id uuid not null references public.ls_customers,
 kind text not null check(kind in('access','correction','closure')), detail text not null check(char_length(detail) between 1 and 1000),
 status text not null default 'pending' check(status in('pending','reviewed')), resolution text, created_at timestamptz not null default now(), reviewed_at timestamptz
);
create table public.ls_notices (
 id uuid primary key default gen_random_uuid(), customer_id uuid not null references public.ls_customers, dedupe text not null,
 title text not null, body text not null, created_at timestamptz not null default now(), read_at timestamptz,
 unique(customer_id,dedupe)
);
do $$declare t text; begin foreach t in array array['ls_plan_templates','ls_suppliers','ls_purchases','ls_customer_settings','ls_privacy_requests','ls_notices'] loop
 execute format('alter table public.%I enable row level security',t);execute format('revoke all on public.%I from public, anon, authenticated',t);
end loop;end$$;
create function public.ls_operational_status() returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('account_ready',f.account_enabled,'booking_ready',f.booking_enabled and s.release_ready,'admin_ready',f.admin_enabled,'media_ready',f.media_enabled)
 from public.ls_release_flags f cross join public.ls_schedule s where f.id and s.id
$$;
create function public.ls_schedule_control(p_ready boolean) returns jsonb language plpgsql security definer set search_path='' as $$
declare future_count bigint:=0; cfg public.ls_schedule%rowtype;begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('booking');perform ls_private.lock_studio();
 select * into cfg from public.ls_schedule where id for update;
 if p_ready is true then
 if cfg.anchor is null or cfg.start_time is null or cfg.end_time is null or cfg.step is null or cfg.horizon is null or cfg.hold is null then raise exception 'Complete a configuração da jornada';end if;
 if not exists(select 1 from public.ls_services where active and duration_minutes is not null) then raise exception 'Configure a duração de pelo menos um serviço';end if;
 if to_regclass('public.luence_bookings') is not null then execute 'select count(*) from public.luence_bookings where booking_date >= $1 and status in (''pending'',''confirmed'')' into future_count using ls_private.local_day();if future_count>0 then raise exception 'Reconcilie reservas legadas futuras antes de abrir a agenda';end if;end if;
 if to_regclass('public.luence_blocked_slots') is not null then execute 'select count(*) from public.luence_blocked_slots where booking_date >= $1' into future_count using ls_private.local_day();if future_count>0 then raise exception 'Reconcilie bloqueios legados futuros antes de abrir a agenda';end if;end if;
 end if;
 update public.ls_schedule set release_ready=coalesce(p_ready,false) where id;
 insert into public.ls_audit(actor,action) values(auth.uid(),case when p_ready then 'schedule_open' else 'schedule_close' end);
 return jsonb_build_object('ok',true,'ready',coalesce(p_ready,false));
end$$;
create function public.ls_admin_ops(p_action text,p_payload jsonb default '{}'::jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare x jsonb:=coalesce(p_payload,'{}'::jsonb); v_id uuid; rid uuid; s public.ls_services%rowtype; l jsonb; q integer; u integer; total bigint:=0; disc bigint; 
 material public.ls_materials%rowtype; cash public.ls_cash%rowtype; expense uuid; qty numeric; amount bigint; plan public.ls_plans%rowtype;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 if p_action='list' then return jsonb_build_object('templates',(select coalesce(jsonb_agg(to_jsonb(t) order by created_at desc),'[]') from public.ls_plan_templates t where active),
 'suppliers',(select coalesce(jsonb_agg(to_jsonb(t) order by name),'[]') from public.ls_suppliers t where active),
 'purchases',(select coalesce(jsonb_agg(to_jsonb(p)||jsonb_build_object('material_name',m.name,'supplier_name',sp.name) order by p.created_at desc),'[]') from public.ls_purchases p join public.ls_materials m on m.id=p.material_id join public.ls_suppliers sp on sp.id=p.supplier_id),
 'privacy',(select coalesce(jsonb_agg(to_jsonb(r)||jsonb_build_object('customer_name',c.full_name) order by r.created_at desc),'[]') from public.ls_privacy_requests r join public.ls_customers c on c.id=r.customer_id));end if;
 perform ls_private.lock_studio();
 case p_action
 when 'template' then
  perform ls_private.require_feature('commercial');
  if jsonb_typeof(x->'lines')<>'array' or jsonb_array_length(x->'lines') not between 1 and 100 then raise exception 'Linhas inválidas';end if;
  for l in select value from jsonb_array_elements(x->'lines') loop
   select * into s from public.ls_services where id=l->>'serviceId' and active;
   if not found then raise exception 'Serviço inválido';end if;
   q:=(l->>'quantity')::integer;u:=(l->>'unit')::integer;
   if q not between 1 and 1000 or u not between 1 and s.price_cents or (l->>'catalogUnit')::integer<>s.price_cents then raise exception 'Atualize o orçamento';end if;
   total:=total+q::bigint*u;
  end loop;
  disc:=(x->>'package_discount')::bigint;if disc<0 or total<=disc then raise exception 'Desconto inválido';end if;
  insert into public.ls_plan_templates(title,terms,lines,package_discount,created_by) values(x->>'title',coalesce(x->>'terms',''),x->'lines',disc,auth.uid()) returning id into v_id;
 when 'renewal_draft' then
  perform ls_private.require_feature('commercial');
  select * into plan from public.ls_plans where id=(x->>'plan_id')::uuid;
  if not found then raise exception 'Contrato não localizado';end if;
  return jsonb_build_object('title',plan.title,'terms',plan.terms,'customer_id',plan.customer_id,'package_discount',plan.package_discount,'lines',(select jsonb_agg(jsonb_build_object('serviceId',ln.service_id,'quantity',ln.quantity,'catalogUnit',sv.price_cents,'unit',least(ln.agreed_unit,sv.price_cents))) from public.ls_plan_lines ln join public.ls_services sv on sv.id=ln.service_id where ln.plan_id=plan.id and sv.active));
 when 'supplier' then
  perform ls_private.require_feature('stock');
  insert into public.ls_suppliers(name,contact,note) values(trim(x->>'name'),coalesce(x->>'contact',''),coalesce(x->>'note','')) returning id into v_id;
 when 'purchase' then
  perform ls_private.require_feature('stock');perform ls_private.require_feature('commercial');
  rid:=(x->>'request_id')::uuid;
  select id into v_id from public.ls_purchases where request_id=rid;
  if found then return jsonb_build_object('ok',true,'id',v_id);end if;
  if not exists(select 1 from public.ls_suppliers where id=(x->>'supplier_id')::uuid and active) then raise exception 'Fornecedor inválido';end if;
  select * into material from public.ls_materials where id=(x->>'material_id')::uuid for update;if not found then raise exception 'Material inválido';end if;
  qty:=(x->>'quantity')::numeric;amount:=(x->>'amount_cents')::bigint;
  if qty<=0 or qty>1000000 or amount<=0 or amount>1000000000 or x->>'method' not in('cash','pix','card') then raise exception 'Compra inválida';end if;
  select * into cash from public.ls_cash where status='open';
  if x->>'method'='cash' and not found then raise exception 'Abra o caixa antes de registrar pagamento em dinheiro';end if;
  insert into public.ls_expenses(description,amount_cents,method,cash_id,request_id) values('Compra de material: '||material.name,amount,x->>'method',cash.id,rid) returning id into expense;
  insert into public.ls_purchases(supplier_id,material_id,quantity,amount_cents,expense_id,batch,expires_on,request_id)
  values((x->>'supplier_id')::uuid,material.id,qty,amount,expense,coalesce(x->>'batch',''),nullif(x->>'expires_on','')::date,rid) returning id into v_id;
  update public.ls_materials set quantity=quantity+qty where id=material.id;
  insert into public.ls_stock_events(material_id,delta,reason,actor) values(material.id,qty,'Compra registrada '||v_id::text,auth.uid());
 when 'privacy_review' then
  v_id:=(x->>'id')::uuid;
  if nullif(trim(x->>'resolution'),'') is null then raise exception 'Informe o encaminhamento';end if;
  update public.ls_privacy_requests set status='reviewed',resolution=left(x->>'resolution',1000),reviewed_at=now() where id=v_id and status='pending';
  if not found then raise exception 'Solicitação indisponível';end if;
 else raise exception 'Operação desconhecida';end case;
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'ops_'||p_action,v_id);
 return jsonb_build_object('ok',true,'id',v_id);
end$$;
create function public.ls_reports(p_from date,p_to date) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare a timestamptz;z timestamptz;begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('commercial');
 if p_from is null or p_to is null or p_to<p_from or p_to-p_from>366 then raise exception 'Período inválido';end if;
 a:=p_from::timestamp at time zone 'America/Sao_Paulo';z:=(p_to+1)::timestamp at time zone 'America/Sao_Paulo';
 return jsonb_build_object('from',p_from,'to',p_to,
 'receipts',(select coalesce(sum(amount_cents),0) from public.ls_receipts where created_at>=a and created_at<z),
 'expenses',(select coalesce(sum(amount_cents),0) from public.ls_expenses where created_at>=a and created_at<z),
 'refunds',(select coalesce(sum(amount_cents),0) from public.ls_refunds where created_at>=a and created_at<z),
 'methods',(select coalesce(jsonb_agg(to_jsonb(m)),'[]') from(select method,count(*) as count,sum(amount_cents) as cents from public.ls_receipts where created_at>=a and created_at<z group by method)m),
 'services',(select coalesce(jsonb_agg(to_jsonb(v)),'[]') from(select service_id,service_name,count(*) filter(where status='completed') as completed,count(*) filter(where status='cancelled') as cancelled,count(*) filter(where status in('completed','cancelled','confirmed','pending','expired')) as total from public.ls_bookings where day between p_from and p_to group by service_id,service_name)v),
 'returning',(select count(*) from(select customer_id from public.ls_bookings where status='completed' and day between p_from and p_to and customer_id is not null group by customer_id having count(*)>1)t),
 'attended_customers',(select count(distinct customer_id) from public.ls_bookings where status='completed' and day between p_from and p_to));
end$$;
create function public.ls_customer_options(p_action text,p_payload jsonb default '{}'::jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare c uuid;x jsonb:=coalesce(p_payload,'{}'::jsonb);begin
 c:=ls_private.customer();
 if p_action='read' then
  insert into public.ls_notices(customer_id,dedupe,title,body)
  select c,'appointment:'||b.id::text,'Próximo atendimento',b.service_name||' · '||to_char(b.day,'DD/MM/YYYY')||' às '||to_char(b.start_time,'HH24:MI')
  from public.ls_bookings b where b.customer_id=c and b.status='confirmed' and b.day between ls_private.local_day() and ls_private.local_day()+2 on conflict(customer_id,dedupe) do nothing;
  insert into public.ls_notices(customer_id,dedupe,title,body)
  select c,'plan:'||p.id::text,'Validade do plano',p.title||' · válido até '||to_char(p.valid_until,'DD/MM/YYYY')
  from public.ls_plans p where p.customer_id=c and p.claimed and not p.refunded and p.valid_until between ls_private.local_day() and ls_private.local_day()+7 on conflict(customer_id,dedupe) do nothing;
  return jsonb_build_object('preferences',(select to_jsonb(s)-'customer_id' from public.ls_customer_settings s where customer_id=c),
  'requests',(select coalesce(jsonb_agg(to_jsonb(r)-'customer_id' order by created_at desc),'[]') from public.ls_privacy_requests r where customer_id=c),
  'notices',(select coalesce(jsonb_agg(to_jsonb(n)-'customer_id' order by created_at desc),'[]') from public.ls_notices n where customer_id=c));
 elsif p_action='save' then
  insert into public.ls_customer_settings(customer_id,shape,finish,notes,reminders) values(c,coalesce(x->>'shape',''),coalesce(x->>'finish',''),coalesce(x->>'notes',''),coalesce((x->>'reminders')::boolean,false))
  on conflict(customer_id) do update set shape=excluded.shape,finish=excluded.finish,notes=excluded.notes,reminders=excluded.reminders,updated_at=now();
 elsif p_action='privacy' then insert into public.ls_privacy_requests(customer_id,kind,detail) values(c,x->>'kind',x->>'detail');
 elsif p_action='read_notice' then update public.ls_notices set read_at=coalesce(read_at,now()) where id=(x->>'id')::uuid and customer_id=c;
 else raise exception 'Operação inválida';end if;
 return jsonb_build_object('ok',true);
end$$;
revoke all on function public.ls_operational_status(),public.ls_schedule_control(boolean),public.ls_admin_ops(text,jsonb),public.ls_reports(date,date),public.ls_customer_options(text,jsonb) from public,anon,authenticated;
grant execute on function public.ls_operational_status() to anon,authenticated;
grant execute on function public.ls_schedule_control(boolean),public.ls_admin_ops(text,jsonb),public.ls_reports(date,date),public.ls_customer_options(text,jsonb) to authenticated;
commit;

begin;
create table public.ls_business_settings(
 id boolean primary key default true check(id),
 controller text not null default '' check(char_length(controller)<=160),
 legal_email text not null default '' check(char_length(legal_email)<=254),
 whatsapp text not null default '' check(whatsapp='' or whatsapp ~ '^\+55[0-9]{10,11}$'),
 instagram text not null default '' check(instagram='' or instagram ~ '^[A-Za-z0-9._]{1,30}$'),
 retention text not null default '' check(char_length(retention)<=2000),
 confirmed boolean not null default false,
 updated_at timestamptz not null default now()
);
insert into public.ls_business_settings(id) values(true);
alter table public.ls_business_settings enable row level security;
revoke all on public.ls_business_settings from public,anon,authenticated;
create function public.ls_admin_setup(p_payload jsonb default null) returns jsonb
language plpgsql security definer set search_path='' as $$
declare x jsonb:=p_payload; c text; e text; w text; i text; r text;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 if x is not null then
  c:=trim(coalesce(x->>'controller',''));e:=trim(coalesce(x->>'legal_email',''));w:=trim(coalesce(x->>'whatsapp',''));i:=trim(coalesce(x->>'instagram',''));r:=trim(coalesce(x->>'retention',''));
  if x->>'confirmed' is distinct from 'true' or char_length(c)<3 or e !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' or char_length(r)<10 then raise exception 'Confirme controlador, e-mail e política de retenção';end if;
  update public.ls_business_settings set controller=c,legal_email=e,whatsapp=w,instagram=i,retention=r,confirmed=true,updated_at=now() where id;
  insert into public.ls_audit(actor,action) values(auth.uid(),'business_settings_confirmed');
 end if;
 return jsonb_build_object('business',(select to_jsonb(b) from public.ls_business_settings b where id),'schedule',(select to_jsonb(s) from public.ls_schedule s where id),'durations',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'name',name,'duration_minutes',duration_minutes) order by sort_order),'[]') from public.ls_services where active),'timezone','America/Sao_Paulo');
end$$;
create function public.ls_public_business() returns jsonb
language sql stable security definer set search_path='' as $$
 select case when confirmed then jsonb_build_object('controller',controller,'legal_email',legal_email,'whatsapp',whatsapp,'instagram',instagram,'retention',retention) else '{}'::jsonb end from public.ls_business_settings where id
$$;
revoke all on function public.ls_admin_setup(jsonb),public.ls_public_business() from public,anon,authenticated;
grant execute on function public.ls_admin_setup(jsonb) to authenticated;
grant execute on function public.ls_public_business() to anon,authenticated;
notify pgrst,'reload schema';
commit;
