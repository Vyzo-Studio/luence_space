-- Luence Space rebuild candidate. DO NOT APPLY TO PRODUCTION before backup, legacy reconciliation and QA.
-- Run on an isolated Supabase project first; requires Supabase auth schema and existing legacy admin table.
begin;
create schema if not exists ls_private;
revoke all on schema ls_private from public, anon, authenticated;
create extension if not exists pgcrypto with schema extensions;
create table public.ls_services (
 id text primary key, name text not null, price_cents integer not null check(price_cents>0),
 duration_minutes integer check(duration_minutes between 1 and 720),
 description text not null, active boolean not null default true, sort_order integer not null
);
insert into public.ls_services values
 ('alongamento','Alongamento',8500,null,'Valor promocional. Cutilagem russa e esmaltação inclusas.',true,1),
 ('molde-f1','Molde F1',8500,150,'Valor promocional. Cutilagem russa e esmaltação inclusas.',true,2),
 ('blindagem','Blindagem',7500,null,'Valor promocional. Cutilagem russa e esmaltação inclusas. Reforço protetor geralmente mais fino sobre a unha natural.',true,3),
 ('banho-de-gel','Banho de gel',7500,null,'Valor promocional. Reforço estrutural e nivelamento sobre a unha natural, sem alongamento.',true,4);
create table public.ls_schedule (
 id boolean primary key default true check(id), anchor date, start_time time, end_time time,
 step integer check(step between 5 and 120), horizon integer check(horizon between 1 and 90), hold integer check(hold between 1 and 30),
 release_ready boolean not null default false, guest_enabled boolean not null default false,
 check(start_time<end_time)
);
insert into public.ls_schedule(id) values(true);
-- Release flags are DBA-controlled and default to denial. No public/admin RPC can enable them.
create table public.ls_release_flags (
 id boolean primary key default true check(id), account_enabled boolean not null default false,
 admin_enabled boolean not null default false, booking_enabled boolean not null default false,
 commercial_enabled boolean not null default false, media_enabled boolean not null default false,
 stock_enabled boolean not null default false
);
insert into public.ls_release_flags(id) values(true);
create table public.ls_customers (
 id uuid primary key default gen_random_uuid(), user_id uuid unique references auth.users(id) on delete set null,
 full_name text not null check(char_length(full_name) between 3 and 160),
 phone text not null check(phone ~ '^\+55[0-9]{10,11}$'),
 preferences text not null default '', created_at timestamptz not null default now()
);
create table public.ls_exceptions (
 id uuid primary key default gen_random_uuid(), day date not null, kind text not null check(kind in('open','block','closed')),
 start_time time not null, end_time time not null, reason text not null default '', check(start_time<end_time)
);
create table public.ls_plans (
 id uuid primary key default gen_random_uuid(), customer_id uuid not null references public.ls_customers,
 title text not null check(char_length(title) between 1 and 160), terms text not null default '',
 valid_until date not null, catalog_cents bigint not null check(catalog_cents>0),
 package_discount bigint not null check(package_discount>=0), agreed_cents bigint not null check(agreed_cents>0 and agreed_cents<=catalog_cents),
 claimed boolean not null default false, refunded boolean not null default false,
 request_id uuid unique not null, created_at timestamptz not null default now()
);
create table public.ls_plan_lines (
 id uuid primary key default gen_random_uuid(), plan_id uuid not null references public.ls_plans,
 service_id text not null references public.ls_services, service_name text not null,
 quantity integer not null check(quantity between 1 and 1000), catalog_unit integer not null check(catalog_unit>0),
 agreed_unit integer not null check(agreed_unit>0 and agreed_unit<=catalog_unit)
);
create table public.ls_codes (
 id uuid primary key default gen_random_uuid(), plan_id uuid not null references public.ls_plans,
 digest bytea unique not null, issued_at timestamptz not null default now(), revoked_at timestamptz, used_at timestamptz
);
create unique index ls_one_active_code on public.ls_codes(plan_id) where revoked_at is null and used_at is null;
create table public.ls_bookings (
 id uuid primary key default gen_random_uuid(), customer_id uuid references public.ls_customers,
 customer_name text not null check(char_length(customer_name) between 3 and 160), phone text not null check(phone ~ '^\+55[0-9]{10,11}$'),
 service_id text not null references public.ls_services, service_name text not null, price_cents integer not null check(price_cents>0), negotiated_cents integer check(negotiated_cents>0 and negotiated_cents<=price_cents),
 duration_minutes integer not null check(duration_minutes between 1 and 720), day date not null, start_time time not null, end_time time not null,
 note text not null default '' check(char_length(note)<=500), look_id uuid, inspiration_id uuid, status text not null default 'pending' check(status in('held','pending','confirmed','completed','cancelled','expired')),
 expires_at timestamptz, plan_line_id uuid references public.ls_plan_lines, request_id uuid unique not null,
 created_at timestamptz not null default now(), check(end_time>start_time)
);
create index ls_bookings_day on public.ls_bookings(day,start_time,end_time);
create table public.ls_credit_events (
 id bigint generated always as identity primary key, line_id uuid not null references public.ls_plan_lines,
 booking_id uuid not null references public.ls_bookings, kind text not null check(kind in('reserve','release','consume')),
 created_at timestamptz not null default now()
);
create unique index ls_credit_consume_once on public.ls_credit_events(booking_id) where kind='consume';
create table public.ls_cash (
 id uuid primary key default gen_random_uuid(), status text not null check(status in('open','closed')),
 opening_cents bigint not null check(opening_cents>=0), counted_cents bigint check(counted_cents>=0), expected_cents bigint,
 reason text, opened_at timestamptz not null default now(), closed_at timestamptz
);
create unique index ls_one_open_cash on public.ls_cash(status) where status='open';
create table public.ls_receipts (
 id uuid primary key default gen_random_uuid(), plan_id uuid references public.ls_plans, booking_id uuid references public.ls_bookings,
 amount_cents bigint not null check(amount_cents>0), method text not null check(method in('cash','pix','card')),
 cash_id uuid references public.ls_cash, request_id uuid unique not null, created_at timestamptz not null default now(),
 check((plan_id is null)<>(booking_id is null))
);
create table public.ls_expenses (
 id uuid primary key default gen_random_uuid(), description text not null, amount_cents bigint not null check(amount_cents>0),
 method text not null check(method in('cash','pix','card')), cash_id uuid references public.ls_cash,
 request_id uuid unique not null, created_at timestamptz not null default now()
);
create table public.ls_refunds (
 id uuid primary key default gen_random_uuid(), plan_id uuid not null unique references public.ls_plans,
 amount_cents bigint not null check(amount_cents>0), method text not null check(method in('cash','pix','card')),
 cash_id uuid references public.ls_cash, reason text not null check(char_length(trim(reason))>0), request_id uuid unique not null,
 created_at timestamptz not null default now()
);
create table public.ls_waitlist (
 id uuid primary key default gen_random_uuid(), customer_id uuid not null references public.ls_customers, service_id text not null references public.ls_services,
 first_day date not null, last_day date not null, note text not null default '' check(char_length(note)<=500),
 status text not null default 'open' check(status in('open','closed')), consent_at timestamptz not null default now(), created_at timestamptz not null default now(),
 check(last_day>=first_day and last_day-first_day<=90)
);
create table public.ls_media (
 id uuid primary key, owner_user_id uuid not null references auth.users, kind text not null check(kind in('portfolio','inspiration')),
 original_path text not null unique, image_path text not null unique, thumb_path text not null unique,
 original_mime text not null check(original_mime in('image/jpeg','image/png')), original_size bigint not null check(original_size between 1 and 12582912),
 consent_at timestamptz not null, created_at timestamptz not null default now()
);
create table public.ls_portfolio (
 id uuid primary key default gen_random_uuid(), title text not null, alt text not null, caption text not null default '',
 image_url text not null, media_id uuid references public.ls_media, category text not null default '', service_id text references public.ls_services, sort_order integer not null default 0,
 status text not null default 'draft' check(status in('draft','published','archived')), created_at timestamptz not null default now()
);
create table public.ls_portfolio_pending (
 look_id uuid primary key references public.ls_portfolio, payload jsonb not null,
 actor uuid not null references auth.users, updated_at timestamptz not null default now()
);
create table public.ls_portfolio_revisions (
 id bigint generated always as identity primary key, look_id uuid not null references public.ls_portfolio,
 payload jsonb not null, actor uuid not null, created_at timestamptz not null default now()
);
create table public.ls_inspiration (
 id uuid primary key default gen_random_uuid(), customer_id uuid not null references public.ls_customers, media_id uuid not null references public.ls_media,
 description text not null default '' check(char_length(description)<=500), removed_at timestamptz, created_at timestamptz not null default now()
);
create table public.ls_legacy_archive (
 source_table text not null, source_key text not null, record jsonb not null, row_digest text not null,
 captured_at timestamptz not null default now(), primary key(source_table,source_key)
);
create table public.ls_site (
 id boolean primary key default true check(id), about text not null default '', faq text not null default '', contact text not null default ''
);
insert into public.ls_site(id) values(true);
create table public.ls_site_revisions (
 id bigint generated always as identity primary key, payload jsonb not null, actor uuid not null, created_at timestamptz not null default now()
);
create table public.ls_favorites (
 customer_id uuid references public.ls_customers, look_id uuid references public.ls_portfolio, primary key(customer_id,look_id)
);
create table public.ls_materials (
 id uuid primary key default gen_random_uuid(), name text not null, unit text not null,
 minimum numeric(14,3) not null check(minimum>=0), quantity numeric(14,3) not null default 0 check(quantity>=0)
);
create table public.ls_stock_events (
 id bigint generated always as identity primary key, material_id uuid not null references public.ls_materials,
 delta numeric(14,3) not null check(delta<>0), reason text not null, actor uuid not null, created_at timestamptz not null default now()
);
create table public.ls_audit (
 id bigint generated always as identity primary key, actor uuid, action text not null, target uuid, created_at timestamptz not null default now()
);
do $$declare t text; begin
 for t in select tablename from pg_tables where schemaname='public' and tablename like 'ls\_%' escape '\' loop
 execute format('alter table public.%I enable row level security',t);
 execute format('revoke all on public.%I from public, anon, authenticated',t);
 end loop;
end$$;

-- All mutable operations serialize over the studio's single resource. Private helpers are never exposed.
create function ls_private.lock_studio() returns void language sql set search_path='' as $$select pg_catalog.pg_advisory_xact_lock(648023114032::bigint)$$;
create function ls_private.require_feature(p_feature text) returns void language plpgsql stable set search_path='' as $$
declare enabled boolean;
begin
 select case p_feature when 'account' then account_enabled when 'admin' then admin_enabled
 when 'booking' then booking_enabled when 'commercial' then commercial_enabled
 when 'media' then media_enabled when 'stock' then stock_enabled else false end into enabled
 from public.ls_release_flags where id;
 if not coalesce(enabled,false) then raise exception 'Operation is not released' using errcode='42501';end if;
end$$;
create function ls_private.local_day() returns date language sql stable set search_path='' as $$select (now() at time zone 'America/Sao_Paulo')::date$$;
create function ls_private.is_admin() returns boolean language sql stable security definer set search_path='' as $$
 select auth.uid() is not null and (auth.jwt()->>'aal')='aal2' and exists(select 1 from public.luence_admin_users where user_id=auth.uid())
$$;
create function ls_private.require_admin() returns void language plpgsql security definer set search_path='' as $$
 begin if not coalesce(ls_private.is_admin(),false) then raise exception 'Access denied' using errcode='42501'; end if; end
$$;
create function ls_private.customer() returns uuid language plpgsql security definer set search_path='' as $$
declare c uuid; n text; p text;
begin
 perform ls_private.require_feature('account');
 if auth.uid() is null or not exists(select 1 from auth.users where id=auth.uid() and email_confirmed_at is not null) then raise exception 'Verified account required' using errcode='42501'; end if;
 select id into c from public.ls_customers where user_id=auth.uid();
 if c is not null then return c; end if;
 select raw_user_meta_data->>'full_name',raw_user_meta_data->>'phone' into n,p from auth.users where id=auth.uid();
 if n is null or p is null then raise exception 'Profile requires secure reconciliation'; end if;
 insert into public.ls_customers(user_id,full_name,phone) values(auth.uid(),n,p) on conflict(user_id) do nothing;
 select id into c from public.ls_customers where user_id=auth.uid(); return c;
end$$;
create function ls_private.plan_received(p_id uuid) returns bigint language sql stable set search_path='' as $$select coalesce(sum(amount_cents),0)::bigint from public.ls_receipts where plan_id=p_id$$;
create function ls_private.line_balance(p_line uuid) returns jsonb language sql stable set search_path='' as $$
 select jsonb_build_object('service_name',l.service_name,'quantity',l.quantity,'available',l.quantity-count(b.id) filter(where b.status in('held','pending','confirmed','completed') and (b.status<>'held' or b.expires_at>now())),'reserved',count(b.id) filter(where b.status in('held','pending','confirmed') and (b.status<>'held' or b.expires_at>now())),'used',count(b.id) filter(where b.status='completed'))
 from public.ls_plan_lines l left join public.ls_bookings b on b.plan_line_id=l.id where l.id=p_line group by l.id
$$;
create function ls_private.expire_holds() returns void language plpgsql set search_path='' as $$
begin
 with expired as (update public.ls_bookings set status='expired' where status='held' and expires_at<=now() returning id,plan_line_id)
 insert into public.ls_credit_events(line_id,booking_id,kind) select plan_line_id,id,'release' from expired where plan_line_id is not null;
end$$;
create function ls_private.available(p_service text,p_day date,p_exclude uuid default null) returns table(start_time time) language sql stable set search_path='' as $$
 with cfg as(select * from public.ls_schedule where id and release_ready and (select booking_enabled from public.ls_release_flags where id) and anchor is not null and step is not null and horizon is not null and hold is not null),
 svc as(select * from public.ls_services where id=p_service and active and duration_minutes is not null),
 candidates as(select (p_day+time '00:00'+make_interval(mins=>m))::time t,(p_day+time '00:00'+make_interval(mins=>m+s.duration_minutes))::time e,m,s.duration_minutes from cfg c cross join svc s cross join lateral generate_series(0,1439,c.step) m
 where p_day between ls_private.local_day() and ls_private.local_day()+c.horizon and m+s.duration_minutes<1440),
 windows as(select c.start_time a,c.end_time b from cfg c where mod(p_day-c.anchor,2)=0
 union all select e.start_time,e.end_time from public.ls_exceptions e where e.day=p_day and e.kind='open'),
 valid as(select x.t from candidates x where (p_day+x.t) at time zone 'America/Sao_Paulo'>now()
 and not exists(select 1 from public.ls_exceptions e where e.day=p_day and e.kind='closed')
 and not exists(select 1 from generate_series(x.m,x.m+x.duration_minutes-1) z where not exists(select 1 from windows w where z>=extract(epoch from w.a)/60 and z<extract(epoch from w.b)/60))
 and not exists(select 1 from public.ls_exceptions e where e.day=p_day and e.kind='block' and x.t<e.end_time and e.start_time<x.e)
 and not exists(select 1 from public.ls_bookings b where b.day=p_day and b.id is distinct from p_exclude and b.status in('held','pending','confirmed','completed') and (b.status<>'held' or b.expires_at>now()) and x.t<b.end_time and b.start_time<x.e))
 select t from valid order by t
$$;
create function ls_private.make_booking(p jsonb,p_customer uuid,p_admin boolean) returns jsonb language plpgsql set search_path='' as $$
declare s public.ls_services%rowtype; cfg public.ls_schedule%rowtype; b public.ls_bookings%rowtype; d date; t time; rid uuid; line uuid; bal jsonb; plan public.ls_plans%rowtype;
begin
 perform ls_private.lock_studio();perform ls_private.expire_holds();
 rid:=(p->>'request_id')::uuid;d:=(p->>'day')::date;t:=(p->>'start_time')::time;
 select * into b from public.ls_bookings where request_id=rid;
 if found then
  if p_customer is not null and b.customer_id=p_customer and b.service_id=p->>'service_id' and b.day=d and b.start_time=t then return jsonb_build_object('id',b.id,'status',b.status); end if;
  raise exception 'Request conflict';
 end if;
 select * into cfg from public.ls_schedule where id;
 perform ls_private.require_feature('booking');
 if not cfg.release_ready then raise exception 'Schedule not enabled';end if;
 if p_customer is null and not p_admin and not cfg.guest_enabled then raise exception 'Sign in required' using errcode='42501';end if;
 select * into s from public.ls_services where id=p->>'service_id' and active and duration_minutes is not null;
 if not found or not exists(select 1 from ls_private.available(s.id,d) a where a.start_time=t) then raise exception 'Slot not available' using errcode='23505';end if;
 if p ? 'plan_line_id' and nullif(p->>'plan_line_id','') is not null then
  line:=(p->>'plan_line_id')::uuid;
  select pl.* into plan from public.ls_plans pl join public.ls_plan_lines l on l.plan_id=pl.id where l.id=line and l.service_id=s.id and pl.customer_id=p_customer and pl.claimed and not pl.refunded and pl.valid_until>=d;
  if not found or ls_private.plan_received(plan.id)<plan.agreed_cents then raise exception 'Plan unavailable';end if;
  bal:=ls_private.line_balance(line);if (bal->>'available')::integer<1 then raise exception 'No credits';end if;
 end if;
 insert into public.ls_bookings(customer_id,customer_name,phone,service_id,service_name,price_cents,duration_minutes,day,start_time,end_time,note,status,expires_at,plan_line_id,request_id)
 values(p_customer,p->>'customer_name',p->>'phone',s.id,s.name,s.price_cents,s.duration_minutes,d,t,t+make_interval(mins=>s.duration_minutes),coalesce(p->>'note',''),case when p_admin then 'confirmed' when coalesce((p->>'hold_only')::boolean,false) then 'held' else 'pending' end,case when not p_admin and coalesce((p->>'hold_only')::boolean,false) then now()+make_interval(mins=>cfg.hold) else null end,line,rid) returning * into b;
 if line is not null then insert into public.ls_credit_events(line_id,booking_id,kind) values(line,b.id,'reserve');end if;
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'booking_create',b.id);
 return jsonb_build_object('ok',true,'id',b.id,'status',b.status,'expires_at',b.expires_at);
end$$;

create function public.ls_catalog() returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(to_jsonb(s)||jsonb_build_object('promotional',true,'inclusions',case when s.id in('alongamento','molde-f1','blindagem') then jsonb_build_array('Esmaltação','Cutilagem russa') else '[]'::jsonb end) order by sort_order),'[]'::jsonb) from public.ls_services s where active
$$;
create function public.ls_content() returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('about',about,'faq',faq,'contact',contact,'portfolio',(select coalesce(jsonb_agg(to_jsonb(p) order by sort_order),'[]'::jsonb) from public.ls_portfolio p where status='published')) from public.ls_site where id
$$;
create function public.ls_slots(p_service text,p_day date) returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('start_time',to_char(a.start_time,'HH24:MI')) order by a.start_time),'[]'::jsonb) from ls_private.available(p_service,p_day) a
$$;
create function public.ls_admin_access() returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('allowed',coalesce(ls_private.is_admin(),false) and coalesce((select admin_enabled from public.ls_release_flags where id),false),'mfa_required',auth.uid() is not null and exists(select 1 from public.luence_admin_users where user_id=auth.uid()) and coalesce(auth.jwt()->>'aal','')<>'aal2')
$$;
create function public.ls_book(p_payload jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare c uuid;begin
 if auth.uid() is not null then c:=ls_private.customer();end if;
 return ls_private.make_booking(p_payload-'hold_only',c,false);
end$$;
create function public.ls_hold(p_payload jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare c uuid; customer public.ls_customers%rowtype; old public.ls_bookings%rowtype;
begin
 c:=ls_private.customer();perform ls_private.lock_studio();perform ls_private.expire_holds();
 select * into customer from public.ls_customers where id=c;
 for old in select * from public.ls_bookings where customer_id=c and status='held' and request_id<>(p_payload->>'request_id')::uuid for update loop
 update public.ls_bookings set status='cancelled' where id=old.id;
 if old.plan_line_id is not null then insert into public.ls_credit_events(line_id,booking_id,kind) values(old.plan_line_id,old.id,'release');end if;
 end loop;
 return ls_private.make_booking(p_payload||jsonb_build_object('hold_only',true,'customer_name',customer.full_name,'phone',customer.phone,'note',''),c,false);
end$$;
create function public.ls_confirm_hold(p_payload jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare c uuid; b public.ls_bookings%rowtype;
begin
 c:=ls_private.customer();perform ls_private.lock_studio();perform ls_private.expire_holds();
 select * into b from public.ls_bookings where id=(p_payload->>'id')::uuid and customer_id=c for update;
 if not found then raise exception 'Hold unavailable';end if;
 if b.status='pending' then return jsonb_build_object('id',b.id,'status',b.status);end if;
 perform ls_private.require_feature('booking');
 if b.status<>'held' or b.expires_at<=now() or not exists(select 1 from public.ls_schedule where id and release_ready) then raise exception 'Hold expired or unavailable';end if;
 if not exists(select 1 from public.ls_services where id=b.service_id and active and duration_minutes=b.duration_minutes and price_cents=b.price_cents) then raise exception 'Service changed; select another slot';end if;
 if nullif(p_payload->>'look_id','') is not null and not exists(select 1 from public.ls_portfolio where id=(p_payload->>'look_id')::uuid and status='published') then raise exception 'Look unavailable';end if;
 if nullif(p_payload->>'inspiration_id','') is not null and not exists(select 1 from public.ls_inspiration where id=(p_payload->>'inspiration_id')::uuid and customer_id=c and removed_at is null) then raise exception 'Inspiration unavailable';end if;
 update public.ls_bookings set status='pending',expires_at=null,customer_name=p_payload->>'customer_name',phone=p_payload->>'phone',note=coalesce(p_payload->>'note',''),look_id=nullif(p_payload->>'look_id','')::uuid,inspiration_id=nullif(p_payload->>'inspiration_id','')::uuid where id=b.id;
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'confirm_hold',b.id);
 return jsonb_build_object('id',b.id,'status','pending');
end$$;
create function public.ls_release_hold(p_id uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare c uuid;b public.ls_bookings%rowtype;begin
 c:=ls_private.customer();perform ls_private.lock_studio();perform ls_private.expire_holds();
 update public.ls_bookings set status='cancelled' where id=p_id and customer_id=c and status='held' returning * into b;
 if found and b.plan_line_id is not null then insert into public.ls_credit_events(line_id,booking_id,kind) values(b.plan_line_id,b.id,'release');end if;
 return jsonb_build_object('ok',true);
end$$;
create function public.ls_account() returns jsonb language plpgsql security definer set search_path='' as $$
declare c uuid;begin
 c:=ls_private.customer();
 return jsonb_build_object(
 'profile',(select jsonb_build_object('full_name',full_name,'phone',phone) from public.ls_customers where id=c),
 'bookings',(select coalesce(jsonb_agg(to_jsonb(b)-'phone'-'request_id' order by day desc,start_time desc),'[]') from public.ls_bookings b where customer_id=c and status<>'held'),
 'plans',(select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'title',p.title,'valid_until',p.valid_until,'claimed',p.claimed,'agreed_cents',p.agreed_cents,'received_cents',ls_private.plan_received(p.id),'fully_paid',ls_private.plan_received(p.id)=p.agreed_cents,'lines',(select coalesce(jsonb_agg(ls_private.line_balance(l.id)||jsonb_build_object('id',l.id,'service_id',l.service_id)),'[]') from public.ls_plan_lines l where l.plan_id=p.id))),'[]') from public.ls_plans p where p.customer_id=c and not refunded),
 'receipts',(select coalesce(jsonb_agg(jsonb_build_object('amount_cents',r.amount_cents,'method',r.method,'created_at',r.created_at) order by r.created_at desc),'[]') from public.ls_receipts r where exists(select 1 from public.ls_plans p where p.id=r.plan_id and p.customer_id=c) or exists(select 1 from public.ls_bookings b where b.id=r.booking_id and b.customer_id=c)),
 'refunds',(select coalesce(jsonb_agg(jsonb_build_object('amount_cents',r.amount_cents,'method',r.method,'created_at',r.created_at)),'[]') from public.ls_refunds r join public.ls_plans p on p.id=r.plan_id where p.customer_id=c),
 'waitlist',(select coalesce(jsonb_agg(to_jsonb(w)),'[]') from public.ls_waitlist w where customer_id=c),
 'inspiration',(select coalesce(jsonb_agg(jsonb_build_object('id',i.id,'media_id',i.media_id,'description',i.description)),'[]') from public.ls_inspiration i where i.customer_id=c and i.removed_at is null),
 'favorites',(select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'title',p.title)),'[]') from public.ls_favorites f join public.ls_portfolio p on p.id=f.look_id where f.customer_id=c and p.status='published')
 );
end$$;
create function public.ls_account_action(p_action text,p_payload jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare c uuid;b public.ls_bookings%rowtype;p public.ls_plans%rowtype;code public.ls_codes%rowtype;d date;t time;pid uuid;
begin
 c:=ls_private.customer();perform ls_private.lock_studio();perform ls_private.expire_holds();
 if p_action in('claim') then perform ls_private.require_feature('commercial');end if;
 if p_action in('reschedule','waitlist') then perform ls_private.require_feature('booking');end if;
 if p_action='favorite' then perform ls_private.require_feature('media');end if;
 if p_action='profile' then update public.ls_customers set full_name=p_payload->>'full_name',phone=p_payload->>'phone' where id=c;
 elsif p_action='claim' then
  select * into code from public.ls_codes where digest=extensions.digest(p_payload->>'code','sha256') and used_at is null and revoked_at is null for update;
  if not found then raise exception 'Invalid code';end if;
  select * into p from public.ls_plans where id=code.plan_id and customer_id=c and not claimed and not refunded and valid_until>=ls_private.local_day();
  if not found or ls_private.plan_received(p.id)<>p.agreed_cents then raise exception 'Invalid code';end if;
  update public.ls_codes set used_at=now() where id=code.id;update public.ls_plans set claimed=true where id=p.id;
 elsif p_action in('cancel','reschedule') then
  select bk.* into b from public.ls_bookings bk where bk.id=(p_payload->>'booking_id')::uuid and bk.customer_id=c and bk.status in('pending','confirmed') and (bk.day+bk.start_time) at time zone 'America/Sao_Paulo'>now() for update;
  if not found then raise exception 'Booking unavailable';end if;
  if p_action='cancel' then
   update public.ls_bookings set status='cancelled' where id=b.id;
   if b.plan_line_id is not null then insert into public.ls_credit_events(line_id,booking_id,kind) values(b.plan_line_id,b.id,'release');end if;
  else
   d:=(p_payload->>'day')::date;t:=(p_payload->>'start_time')::time;
   if not exists(select 1 from public.ls_services where id=b.service_id and duration_minutes=b.duration_minutes) then raise exception 'Duration changed; administrative review required';end if;
   if p_payload->>'service_id' is distinct from b.service_id or not exists(select 1 from ls_private.available(b.service_id,d,b.id) a where a.start_time=t) then raise exception 'Slot unavailable';end if;
   if b.plan_line_id is not null and not exists(select 1 from public.ls_plan_lines l join public.ls_plans pl on pl.id=l.plan_id where l.id=b.plan_line_id and pl.valid_until>=d and not pl.refunded) then raise exception 'Plan expired';end if;
   if t+make_interval(mins=>b.duration_minutes)<=t then raise exception 'Invalid duration';end if;
   update public.ls_bookings set day=d,start_time=t,end_time=t+make_interval(mins=>b.duration_minutes) where id=b.id;
   return jsonb_build_object('ok',true,'id',b.id);
  end if;
 elsif p_action='waitlist' then
 if p_payload->>'consent' is distinct from 'on' or (p_payload->>'first_day')::date<ls_private.local_day() or not exists(select 1 from public.ls_services where id=p_payload->>'service_id' and active) then raise exception 'Invalid waitlist request';end if;
 insert into public.ls_waitlist(customer_id,service_id,first_day,last_day,note) values(c,p_payload->>'service_id',(p_payload->>'first_day')::date,(p_payload->>'last_day')::date,coalesce(p_payload->>'note',''));
 elsif p_action='close_waitlist' then update public.ls_waitlist set status='closed' where id=(p_payload->>'id')::uuid and customer_id=c;
 elsif p_action='remove_inspiration' then update public.ls_inspiration set removed_at=now() where id=(p_payload->>'id')::uuid and customer_id=c and removed_at is null;
 elsif p_action='remove_favorite' then delete from public.ls_favorites where customer_id=c and look_id=(p_payload->>'id')::uuid;
 elsif p_action='favorite' then insert into public.ls_favorites(customer_id,look_id) select c,id from public.ls_portfolio where id=(p_payload->>'id')::uuid and status='published' on conflict do nothing;
 else raise exception 'Unknown action';end if;
 insert into public.ls_audit(actor,action) values(auth.uid(),'account_'||p_action);
 return jsonb_build_object('ok',true);
end$$;

create function public.ls_admin_read(p_section text) returns jsonb language plpgsql security definer set search_path='' as $$
declare d date:=ls_private.local_day();begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 case p_section
 when 'hoje' then return jsonb_build_object('today_count',(select count(*) from public.ls_bookings where day=d and status in('pending','confirmed','completed')),'pending_count',(select count(*) from public.ls_bookings where status='pending'),'customer_count',(select count(*) from public.ls_customers),'received_today',(select coalesce(sum(amount_cents),0) from public.ls_receipts where (created_at at time zone 'America/Sao_Paulo')::date=d),'active_plans',(select count(*) from public.ls_plans p where claimed and not refunded and valid_until>=d and ls_private.plan_received(p.id)=agreed_cents),'low_stock',(select count(*) from public.ls_materials where quantity<minimum),'bookings',(select coalesce(jsonb_agg(to_jsonb(b) order by day,start_time),'[]') from (select * from public.ls_bookings where day>=d and status in('pending','confirmed') order by day,start_time limit 20)b));
 when 'agenda' then return jsonb_build_object('bookings',(select coalesce(jsonb_agg(to_jsonb(b) order by day,start_time),'[]') from public.ls_bookings b),'exceptions',(select coalesce(jsonb_agg(to_jsonb(e) order by day),'[]') from public.ls_exceptions e),'waitlist',(select coalesce(jsonb_agg(to_jsonb(w)||jsonb_build_object('customer_name',c.full_name,'phone',c.phone,'service_name',s.name) order by w.first_day),'[]') from public.ls_waitlist w join public.ls_customers c on c.id=w.customer_id join public.ls_services s on s.id=w.service_id where w.status='open'));
 when 'clientes' then return jsonb_build_object('customers',(select coalesce(jsonb_agg(to_jsonb(c) order by full_name),'[]') from public.ls_customers c),'bookings',(select coalesce(jsonb_agg(to_jsonb(b)),'[]') from public.ls_bookings b),'plans',(select coalesce(jsonb_agg(to_jsonb(p)),'[]') from public.ls_plans p));
 when 'planos' then return jsonb_build_object('customers',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'full_name',full_name) order by full_name),'[]') from public.ls_customers),'plans',(select coalesce(jsonb_agg(to_jsonb(p)||jsonb_build_object('customer_name',c.full_name,'received_cents',ls_private.plan_received(p.id)) order by p.created_at desc),'[]') from public.ls_plans p join public.ls_customers c on c.id=p.customer_id));
 when 'financeiro' then return jsonb_build_object('received_total',(select coalesce(sum(amount_cents),0) from public.ls_receipts),'refunds_total',(select coalesce(sum(amount_cents),0) from public.ls_refunds),'refunds',(select coalesce(jsonb_agg(to_jsonb(r)),'[]') from public.ls_refunds r),'expenses_total',(select coalesce(sum(amount_cents),0) from public.ls_expenses),'receipts',(select coalesce(jsonb_agg(to_jsonb(r) order by created_at desc),'[]') from public.ls_receipts r),'bookings',(select coalesce(jsonb_agg(to_jsonb(b)),'[]') from public.ls_bookings b where plan_line_id is null and status='completed'),'cash',(select to_jsonb(c) from public.ls_cash c order by opened_at desc limit 1));
 when 'site' then return jsonb_build_object('content',(select to_jsonb(s) from public.ls_site s where id),'portfolio',(select coalesce(jsonb_agg(to_jsonb(pf)||coalesce(pd.payload,'{}'::jsonb)||jsonb_build_object('id',pf.id,'status',pf.status,'has_draft',pd.look_id is not null) order by pf.sort_order),'[]') from public.ls_portfolio pf left join public.ls_portfolio_pending pd on pd.look_id=pf.id));
 when 'configuracoes' then return jsonb_build_object('schedule',(select to_jsonb(s)-'release_ready'-'guest_enabled' from public.ls_schedule s where id));
 when 'materiais' then return jsonb_build_object('materials',(select coalesce(jsonb_agg(to_jsonb(m) order by name),'[]') from public.ls_materials m));
 when 'legado' then return jsonb_build_object('records',(select coalesce(jsonb_agg(jsonb_build_object('source_table',source_table,'source_key',source_key,'record',record,'captured_at',captured_at) order by source_table),'[]') from public.ls_legacy_archive));
 when 'auditoria' then return jsonb_build_object('audit',(select coalesce(jsonb_agg(to_jsonb(a) order by created_at desc),'[]') from (select * from public.ls_audit order by created_at desc limit 100)a));
 else raise exception 'Unknown section';end case;
end$$;
create function public.ls_admin_action(p_action text,p_payload jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare x jsonb:=p_payload; v_id uuid; rid uuid; c uuid; b public.ls_bookings%rowtype; p public.ls_plans%rowtype; s public.ls_services%rowtype; line jsonb; q integer; u integer; cat bigint:=0; sub bigint:=0; disc bigint; agreed bigint; amount bigint; already bigint; cash public.ls_cash%rowtype; code text; d date; t time; e time; kind text; expected bigint;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 if p_action in('manual_booking','booking_status','exception','remove_exception','schedule','duration','close_waitlist') then perform ls_private.require_feature('booking');end if;
 if p_action in('create_plan','plan_receipt','booking_receipt','refund_plan','issue_code','cash_open','cash_close','expense') then perform ls_private.require_feature('commercial');end if;
 if p_action in('content','portfolio_draft','portfolio_edit','portfolio_publish','portfolio_archive','portfolio_restore') then perform ls_private.require_feature('media');end if;
 if p_action in('material','stock_adjust') then perform ls_private.require_feature('stock');end if;
 perform ls_private.lock_studio();perform ls_private.expire_holds();
 case p_action
 when 'customer' then
 insert into public.ls_customers(full_name,phone,preferences) values(x->>'full_name',x->>'phone',coalesce(x->>'preferences','')) returning id into v_id;
 when 'manual_booking' then return ls_private.make_booking(x,null,true);
 when 'booking_status' then
 select * into b from public.ls_bookings where id=(x->>'id')::uuid for update;
 if not found then raise exception 'Booking not found';end if;
 kind:=x->>'status';
 if b.status=kind then return jsonb_build_object('ok',true);end if;
 if not ((b.status='pending' and kind in('confirmed','cancelled')) or (b.status='confirmed' and kind in('completed','cancelled'))) then raise exception 'Invalid transition';end if;
 update public.ls_bookings set status=kind,expires_at=null where id=b.id;v_id:=b.id;
 if b.plan_line_id is not null and kind in('completed','cancelled') then insert into public.ls_credit_events(line_id,booking_id,kind) values(b.plan_line_id,b.id,case when kind='completed' then 'consume' else 'release' end);end if;
 when 'exception' then
 d:=(x->>'day')::date;kind:=x->>'kind';t:=(x->>'start_time')::time;e:=(x->>'end_time')::time;
 if kind='closed' then t:=time '00:00';e:=time '24:00';end if;
 if kind in('closed','block') and exists(select 1 from public.ls_bookings where day=d and status in('held','pending','confirmed') and start_time<e and t<end_time) then raise exception 'Conflicting booking';end if;
 insert into public.ls_exceptions(day,kind,start_time,end_time,reason) values(d,kind,t,e,coalesce(x->>'reason','')) returning id into v_id;
 when 'remove_exception' then
 v_id:=(x->>'id')::uuid;
 if exists(select 1 from public.ls_exceptions a join public.ls_bookings b on a.day=b.day where a.id=v_id and a.kind='open' and b.status in('held','pending','confirmed') and b.start_time<a.end_time and a.start_time<b.end_time) then raise exception 'Conflicting booking';end if;
 delete from public.ls_exceptions where id=v_id;
 when 'schedule' then
 if x->>'verified' is distinct from 'on' then raise exception 'Confirmation required';end if;
 if exists(select 1 from public.ls_bookings where day>=ls_private.local_day() and status in('held','pending','confirmed')) then raise exception 'Reconcile existing bookings before changing schedule';end if;
 update public.ls_schedule set anchor=(x->>'anchor')::date,start_time=(x->>'start_time')::time,end_time=(x->>'end_time')::time,step=(x->>'step')::integer,horizon=(x->>'horizon')::integer,hold=(x->>'hold')::integer where id;
 when 'duration' then update public.ls_services set duration_minutes=(x->>'duration')::integer where id=x->>'service_id';
 when 'create_plan' then
 rid:=(x->>'request_id')::uuid;select * into p from public.ls_plans where request_id=rid;if found then return jsonb_build_object('ok',true,'id',p.id);end if;
 if jsonb_typeof(x->'lines')<>'array' or jsonb_array_length(x->'lines') not between 1 and 100 then raise exception 'Invalid lines';end if;
 for line in select value from jsonb_array_elements(x->'lines') loop
 select * into s from public.ls_services where id=line->>'serviceId' and active;
 if not found then raise exception 'Invalid service';end if;
 q:=(line->>'quantity')::integer;u:=(line->>'unit')::integer;
 if q not between 1 and 1000 or u not between 1 and s.price_cents or (line->>'catalogUnit')::integer<>s.price_cents then raise exception 'Invalid or stale quote';end if;
 cat:=cat+q::bigint*s.price_cents;sub:=sub+q::bigint*u;
 end loop;
 disc:=(x->>'package_discount')::bigint;agreed:=sub-disc;
 if disc<0 or agreed<=0 or agreed<>(x->>'expected_total')::bigint or (x->>'valid_until')::date<ls_private.local_day() then raise exception 'Invalid quote';end if;
 insert into public.ls_plans(customer_id,title,terms,valid_until,catalog_cents,package_discount,agreed_cents,request_id) values((x->>'customer_id')::uuid,x->>'title',coalesce(x->>'terms',''),(x->>'valid_until')::date,cat,disc,agreed,rid) returning id into v_id;
 for line in select value from jsonb_array_elements(x->'lines') loop
 select * into s from public.ls_services where id=line->>'serviceId';
 insert into public.ls_plan_lines(plan_id,service_id,service_name,quantity,catalog_unit,agreed_unit) values(v_id,s.id,s.name,(line->>'quantity')::integer,s.price_cents,(line->>'unit')::integer);
 end loop;
 when 'plan_receipt','booking_receipt' then
 rid:=(x->>'request_id')::uuid;amount:=(x->>'amount_cents')::bigint;kind:=x->>'method';
 if exists(select 1 from public.ls_receipts where request_id=rid) then return jsonb_build_object('ok',true);end if;
 if amount<=0 or kind not in('cash','pix','card') then raise exception 'Invalid receipt';end if;
 select * into cash from public.ls_cash where status='open';if kind='cash' and not found then raise exception 'Open cash first';end if;
 if p_action='plan_receipt' then
 select * into p from public.ls_plans where id=(x->>'plan_id')::uuid and not refunded for update;
 if not found or ls_private.plan_received(p.id)+amount>p.agreed_cents then raise exception 'Invalid balance';end if;
 insert into public.ls_receipts(plan_id,amount_cents,method,cash_id,request_id) values(p.id,amount,kind,cash.id,rid) returning id into v_id;
 else
 select * into b from public.ls_bookings where id=(x->>'booking_id')::uuid and status='completed' and plan_line_id is null for update;
 if not found then raise exception 'Invalid booking';end if;
 agreed:=(x->>'agreed_cents')::bigint;select coalesce(sum(amount_cents),0) into already from public.ls_receipts where booking_id=b.id;
 if agreed not between 1 and b.price_cents or already+amount>agreed then raise exception 'Invalid balance';end if;
 if b.negotiated_cents is not null and agreed<>b.negotiated_cents then raise exception 'Negotiated amount cannot be silently changed';end if;
 if b.negotiated_cents is null then update public.ls_bookings set negotiated_cents=agreed where id=b.id;end if;
 insert into public.ls_receipts(booking_id,amount_cents,method,cash_id,request_id) values(b.id,amount,kind,cash.id,rid) returning id into v_id;
 end if;
 when 'refund_plan' then
 rid:=(x->>'request_id')::uuid;
 if exists(select 1 from public.ls_refunds where request_id=rid) then return jsonb_build_object('ok',true);end if;
 select * into p from public.ls_plans where id=(x->>'plan_id')::uuid and not refunded for update;
 if not found or ls_private.plan_received(p.id)<>p.agreed_cents then raise exception 'Only fully paid unused plans may be refunded';end if;
 if exists(select 1 from public.ls_plan_lines l join public.ls_bookings b on b.plan_line_id=l.id where l.plan_id=p.id and b.status in('held','pending','confirmed','completed')) then raise exception 'Plan has reserved or used credits';end if;
 select * into cash from public.ls_cash where status='open';if x->>'method'='cash' and not found then raise exception 'Open cash first';end if;
 insert into public.ls_refunds(plan_id,amount_cents,method,cash_id,reason,request_id) values(p.id,p.agreed_cents,x->>'method',cash.id,x->>'reason',rid) returning id into v_id;
 update public.ls_plans set refunded=true where id=p.id;
 update public.ls_codes set revoked_at=now() where plan_id=p.id and used_at is null and revoked_at is null;
 when 'close_waitlist' then
 v_id:=(x->>'id')::uuid;update public.ls_waitlist set status='closed' where id=v_id;
 when 'issue_code' then
 select * into p from public.ls_plans where id=(x->>'plan_id')::uuid and not claimed and not refunded and valid_until>=ls_private.local_day() for update;
 if not found or ls_private.plan_received(p.id)<>p.agreed_cents or not exists(select 1 from public.ls_customers where id=p.customer_id and user_id is not null) then raise exception 'Paid verified customer required';end if;
 update public.ls_codes set revoked_at=now() where plan_id=p.id and used_at is null and revoked_at is null;
 code:=encode(extensions.gen_random_bytes(16),'hex');
 insert into public.ls_codes(plan_id,digest) values(p.id,extensions.digest(code,'sha256'));
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'issue_code',p.id);
 return jsonb_build_object('ok',true,'code',code);
 when 'cash_open' then insert into public.ls_cash(status,opening_cents) values('open',(x->>'opening_cents')::bigint) returning id into v_id;
 when 'cash_close' then
 select * into cash from public.ls_cash where status='open' for update;if not found then raise exception 'Cash not open';end if;
 expected:=cash.opening_cents+(select coalesce(sum(amount_cents),0) from public.ls_receipts where cash_id=cash.id and method='cash')-(select coalesce(sum(amount_cents),0) from public.ls_expenses where cash_id=cash.id and method='cash')-(select coalesce(sum(amount_cents),0) from public.ls_refunds where cash_id=cash.id and method='cash');
 amount:=(x->>'counted_cents')::bigint;if amount<>expected and nullif(trim(x->>'reason'),'') is null then raise exception 'Justification required';end if;
 update public.ls_cash set status='closed',counted_cents=amount,expected_cents=expected,reason=x->>'reason',closed_at=now() where id=cash.id;v_id:=cash.id;
 when 'expense' then
 rid:=(x->>'request_id')::uuid;select * into cash from public.ls_cash where status='open';if x->>'method'='cash' and not found then raise exception 'Open cash first';end if;
 insert into public.ls_expenses(description,amount_cents,method,cash_id,request_id) values(x->>'description',(x->>'amount_cents')::bigint,x->>'method',cash.id,rid) on conflict(request_id) do nothing returning id into v_id;
 when 'content' then
 insert into public.ls_site_revisions(payload,actor) select to_jsonb(s),auth.uid() from public.ls_site s where id;
 update public.ls_site set about=coalesce(x->>'about',''),faq=coalesce(x->>'faq',''),contact=coalesce(x->>'contact','') where id;
 when 'portfolio_draft' then raise exception 'Use validated private media upload';
 when 'portfolio_edit' then
 v_id:=(x->>'id')::uuid;
 if nullif(trim(x->>'title'),'') is null or nullif(trim(x->>'alt'),'') is null or (x->>'sort_order')::integer<0 then raise exception 'Invalid portfolio metadata';end if;
 select to_jsonb(pf) into line from public.ls_portfolio pf where pf.id=v_id for update;
 if not found then raise exception 'Look not found';end if;
 if nullif(x->>'service_id','') is not null and not exists(select 1 from public.ls_services where id=x->>'service_id' and active) then raise exception 'Service not available';end if;
 if line->>'status'='published' then
 insert into public.ls_portfolio_pending(look_id,payload,actor)
 values(v_id,jsonb_build_object('title',x->>'title','alt',x->>'alt','caption',coalesce(x->>'caption',''),'category',coalesce(x->>'category',''),'service_id',nullif(x->>'service_id',''),'sort_order',(x->>'sort_order')::integer),auth.uid())
 on conflict(look_id) do update set payload=public.ls_portfolio_pending.payload||excluded.payload,actor=excluded.actor,updated_at=now();
 else
 insert into public.ls_portfolio_revisions(look_id,payload,actor) values(v_id,line,auth.uid());
 update public.ls_portfolio set title=x->>'title',alt=x->>'alt',caption=coalesce(x->>'caption',''),category=coalesce(x->>'category',''),service_id=nullif(x->>'service_id',''),sort_order=(x->>'sort_order')::integer where id=v_id;
 end if;
 when 'portfolio_publish' then
 v_id:=(x->>'id')::uuid;
 select to_jsonb(pf) into line from public.ls_portfolio pf where pf.id=v_id for update;
 if not found then raise exception 'Look not found';end if;
 line:=line||coalesce((select payload from public.ls_portfolio_pending where look_id=v_id),'{}'::jsonb);
 if not exists(select 1 from public.ls_media m where m.id=(line->>'media_id')::uuid and m.kind='portfolio' and m.consent_at is not null) then raise exception 'Validated consented media required';end if;
 if nullif(trim(line->>'title'),'') is null or nullif(trim(line->>'alt'),'') is null then raise exception 'Missing required metadata';end if;
 insert into public.ls_portfolio_revisions(look_id,payload,actor) select pf.id,to_jsonb(pf),auth.uid() from public.ls_portfolio pf where pf.id=v_id;
 update public.ls_portfolio set title=line->>'title',alt=line->>'alt',caption=coalesce(line->>'caption',''),category=coalesce(line->>'category',''),media_id=(line->>'media_id')::uuid,image_url=line->>'image_url',service_id=line->>'service_id',sort_order=(line->>'sort_order')::integer,status='published' where id=v_id;
 delete from public.ls_portfolio_pending where look_id=v_id;
 when 'portfolio_archive' then
 v_id:=(x->>'id')::uuid;
 insert into public.ls_portfolio_revisions(look_id,payload,actor) select pf.id,to_jsonb(pf),auth.uid() from public.ls_portfolio pf where pf.id=v_id;
 update public.ls_portfolio set status='archived' where id=v_id;
 when 'portfolio_restore' then
 v_id:=(x->>'id')::uuid;
 select payload into line from public.ls_portfolio_revisions where look_id=v_id order by id desc limit 1;
 if not found then raise exception 'Revision not found';end if;
 -- A restore is a draft; never disrupt the currently published revision.
 insert into public.ls_portfolio_pending(look_id,payload,actor)
 values(v_id,line-'id'-'status'-'created_at',auth.uid())
 on conflict(look_id) do update set payload=excluded.payload,actor=excluded.actor,updated_at=now();
 when 'material' then insert into public.ls_materials(name,unit,minimum) values(x->>'name',x->>'unit',(x->>'minimum')::numeric) returning id into v_id;
 when 'stock_adjust' then
 v_id:=(x->>'id')::uuid;update public.ls_materials set quantity=quantity+(x->>'delta')::numeric where id=v_id;
 if not found then raise exception 'Material not found';end if;
 insert into public.ls_stock_events(material_id,delta,reason,actor) values(v_id,(x->>'delta')::numeric,x->>'reason',auth.uid());
 else raise exception 'Unknown action';end case;
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'admin_'||p_action,v_id);
 return jsonb_build_object('ok',true,'id',v_id);
end$$;
-- Default deny. The only exposed functions are explicit guarded RPCs.
revoke all on all functions in schema ls_private from public, anon, authenticated;
revoke all on function public.ls_catalog(),public.ls_content(),public.ls_slots(text,date),public.ls_admin_access(),public.ls_book(jsonb),public.ls_hold(jsonb),public.ls_confirm_hold(jsonb),public.ls_release_hold(uuid),public.ls_account(),public.ls_account_action(text,jsonb),public.ls_admin_read(text),public.ls_admin_action(text,jsonb) from public,anon,authenticated;
grant execute on function public.ls_catalog(),public.ls_content(),public.ls_slots(text,date) to anon,authenticated;
grant execute on function public.ls_book(jsonb),public.ls_hold(jsonb),public.ls_confirm_hold(jsonb),public.ls_release_hold(uuid),public.ls_account(),public.ls_account_action(text,jsonb),public.ls_admin_access(),public.ls_admin_read(text),public.ls_admin_action(text,jsonb) to authenticated;
-- Guest access intentionally not granted pending abuse safeguards. Existing public legacy objects unchanged.
commit;
