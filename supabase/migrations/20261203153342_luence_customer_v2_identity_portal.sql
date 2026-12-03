create or replace function luence_membership_private.normalize_br_phone(p_input text) returns text
language plpgsql immutable set search_path='' as $$
declare p text:=btrim(coalesce(p_input,'')); digits text; ddd text;
begin
 if p='' or p !~ '^\+?[0-9() .-]+$' then raise exception 'Nome ou WhatsApp inválido.';end if;
 digits:=regexp_replace(p,'[^0-9]','','g');
 if left(p,1)='+' and (left(digits,2)<>'55' or length(digits) not in (12,13)) then raise exception 'Nome ou WhatsApp inválido.';end if;
 if length(digits) in (12,13) and left(digits,2)='55' then digits:=substr(digits,3);end if;
 ddd:=left(digits,2);
 if ddd not in ('11','12','13','14','15','16','17','18','19','21','22','24','27','28','31','32','33','34','35','37','38','41','42','43','44','45','46','47','48','49','51','53','54','55','61','62','63','64','65','66','67','68','69','71','73','74','75','77','79','81','82','83','84','85','86','87','88','89','91','92','93','94','95','96','97','98','99') or digits !~ '^[0-9]{2}([2-5][0-9]{7}|9[0-9]{8})$' then raise exception 'Nome ou WhatsApp inválido.';end if;
 return '+55'||digits;
end;$$;

-- Fail closed until a provider, recovery and rate limits are verified and explicitly activated.
create or replace function luence_membership_private.phone_login_enabled() returns boolean language sql stable set search_path='' as $$ select false; $$;
create or replace function luence_membership_private.verified_identity() returns text language sql stable set search_path='' as $$
 select case when u.email_confirmed_at is not null and nullif(u.email,'') is not null then 'email'
 when u.phone_confirmed_at is not null and nullif(u.phone,'') is not null and luence_membership_private.phone_login_enabled() then 'phone' else null end from auth.users u where u.id=auth.uid();
$$;
create or replace function luence_membership_private.require_verified_identity() returns text language plpgsql stable set search_path='' as $$
declare k text:=luence_membership_private.verified_identity();
begin if k is null then raise exception 'Confirme sua identidade antes de continuar.' using errcode='42501';end if;return k;end;$$;
create or replace function public.luence_membership_register_profile(p_name text,p_phone text) returns uuid
language plpgsql security definer set search_path='' as $$
declare v uuid; n text:=btrim(coalesce(p_name,'')); p text:=luence_membership_private.normalize_br_phone(p_phone); k text; verified text;
begin
 k:=luence_membership_private.require_verified_identity();
 if char_length(n) not between 2 and 80 then raise exception 'Nome ou WhatsApp inválido.';end if;
 if k='phone' then
  select luence_membership_private.normalize_br_phone(u.phone) into verified from auth.users u where u.id=auth.uid();
  if verified is distinct from p then raise exception 'Confirme o WhatsApp da sua conta.' using errcode='42501';end if;
  if exists(select 1 from luence_membership_private.customers c where c.user_id=auth.uid() and c.phone<>substr(p,4)) then raise exception 'Solicite conferência presencial para alterar o WhatsApp.' using errcode='42501';end if;
 end if;
 insert into luence_membership_private.customers(user_id,name,phone) values(auth.uid(),n,substr(p,4)) on conflict(user_id) do update set name=excluded.name,phone=excluded.phone returning id into v;
 return v;
end;$$;
CREATE OR REPLACE FUNCTION public.luence_membership_claim_invite(p_token text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare i luence_membership_private.customer_invites%rowtype; c luence_membership_private.customers%rowtype; u uuid:=auth.uid();
begin
 perform luence_membership_private.require_verified_identity();
 if p_token is null or btrim(p_token)!~'^[a-f0-9]{64}$' then raise exception 'Convite inválido ou expirado.';end if;
 select * into i from luence_membership_private.customer_invites where token_hash=encode(sha256(convert_to(btrim(p_token),'UTF8')),'hex') for update;
 if not found or i.used_at is not null or i.revoked_at is not null or i.expires_at<=now() then raise exception 'Convite inválido ou expirado.';end if;
 if exists(select 1 from luence_membership_private.customers where user_id=u) then raise exception 'Esta conta já possui perfil. Solicite assistência da Luence.';end if;
 select * into c from luence_membership_private.customers where id=i.customer_id for update;
 if c.user_id is not null then raise exception 'Convite inválido ou expirado.';end if;
 if luence_membership_private.verified_identity()='phone' and not exists(select 1 from auth.users a where a.id=u and luence_membership_private.normalize_br_phone(a.phone)=luence_membership_private.normalize_br_phone(c.phone)) then raise exception 'Convite inválido ou expirado.';end if;
 update luence_membership_private.customers set user_id=u where id=c.id;
 update luence_membership_private.customer_invites set used_at=now() where id=i.id;
 insert into luence_membership_private.account_link_events(customer_id,event,actor) values(c.id,'invite_claimed',u);return c.id;
end; $function$;
CREATE OR REPLACE FUNCTION public.luence_membership_admin_create_customer(p_request_id uuid, p_name text, p_phone text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare n text:=btrim(coalesce(p_name,''));p text;v uuid;old luence_membership_private.customers%rowtype;
begin
 perform luence_membership_private.require_admin();
 p:=substr(luence_membership_private.normalize_br_phone(p_phone),4);
 if p_request_id is null or char_length(n) not between 2 and 80 or p !~ '^[0-9]{10,11}$' then raise exception 'Nome ou WhatsApp inválido.';end if;
 perform pg_advisory_xact_lock(hashtextextended('luence-member-customer|'||p_request_id::text,0));
 select * into old from luence_membership_private.customers where creation_request_id=p_request_id;
 if found then if old.name<>n or old.phone<>p then raise exception 'Referência reutilizada.';end if;return old.id;end if;
 insert into luence_membership_private.customers(name,phone,creation_request_id) values(n,p,p_request_id) returning id into v;return v;
end; $function$;
CREATE OR REPLACE FUNCTION public.luence_membership_request(p_plan_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v uuid; cid uuid:=luence_membership_private.customer_id();
begin
 if not exists(select 1 from luence_membership_private.plans p where p.id=p_plan_id and p.active and p.published and exists(select 1 from luence_membership_private.plan_services s where s.plan_id=p.id) and not exists(select 1 from luence_membership_private.plan_services s join public.luence_services a on a.id=s.service_id where s.plan_id=p.id and not a.active)) then raise exception 'Plano indisponível.'; end if;
 insert into luence_membership_private.requests(customer_id,plan_id) values(cid,p_plan_id) on conflict(customer_id,plan_id) where status='pending' do update set status='pending' returning id into v; return v;
end; $function$;

create or replace function public.luence_membership_me() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare v uuid; k text; d date:=timezone('America/Sao_Paulo',now())::date;
begin
 k:=luence_membership_private.require_verified_identity();
 select id into v from luence_membership_private.customers where user_id=auth.uid();
 return jsonb_build_object('server_date',d,'server_now',now(),'identity_kind',k,
 'profile',(select jsonb_build_object('id',c.id,'name',c.name,'phone',c.phone,'phone_verified',exists(select 1 from auth.users a where a.id=auth.uid() and a.phone_confirmed_at is not null and regexp_replace(a.phone,'[^0-9]','','g') in (c.phone,'55'||c.phone))) from luence_membership_private.customers c where c.id=v),
 'contracts',coalesce((select jsonb_agg((luence_membership_private.contract_json(c.id)-'created_by'-'request_id'-'customer_id')||jsonb_build_object('last_eligible_date',c.end_date-1) order by c.created_at desc) from luence_membership_private.contracts c where c.customer_id=v),'[]'::jsonb),
 'payments',coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'contract_id',p.contract_id,'amount_cents',p.amount_cents,'method',p.method,'received_on',p.received_on,'plan_name',c.plan_name) order by p.created_at desc) from luence_membership_private.payments p join luence_membership_private.contracts c on c.id=p.contract_id where c.customer_id=v),'[]'::jsonb),
 'history',coalesce((select jsonb_agg(to_jsonb(h) order by h.created_at desc) from (
 select m.created_at,m.kind as event,c.plan_name,s.service_name,m.quantity,case when m.kind='redeem' and exists(select 1 from luence_membership_private.booking_links l where l.booking_id=m.request_id and l.contract_id=c.id) then m.request_id else null end as booking_id
 from luence_membership_private.movements m join luence_membership_private.contracts c on c.id=m.contract_id join luence_membership_private.contract_services s on s.contract_id=c.id and s.service_id=m.service_id where c.customer_id=v
 union all
 select e.created_at,e.event,c.plan_name,b.service_name,1,e.booking_id from luence_membership_private.booking_events e join luence_membership_private.booking_links l on l.booking_id=e.booking_id join luence_membership_private.contracts c on c.id=l.contract_id join public.luence_bookings b on b.id=l.booking_id where l.customer_id=v and e.event in ('reserve','release')
 order by created_at desc limit 200) h),'[]'::jsonb));
end;$$;
revoke all on function luence_membership_private.normalize_br_phone(text),luence_membership_private.phone_login_enabled(),luence_membership_private.verified_identity(),luence_membership_private.require_verified_identity() from public,anon,authenticated;
revoke all on function public.luence_membership_register_profile(text,text),public.luence_membership_claim_invite(text),public.luence_membership_admin_create_customer(uuid,text,text),public.luence_membership_request(uuid),public.luence_membership_me() from public,anon;
grant execute on function public.luence_membership_register_profile(text,text),public.luence_membership_claim_invite(text),public.luence_membership_admin_create_customer(uuid,text,text),public.luence_membership_request(uuid),public.luence_membership_me() to authenticated;
