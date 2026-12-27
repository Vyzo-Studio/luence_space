begin;
-- Offline intake is a separate documented professional attestation, never an
-- automatically fabricated online identity or online account consent.
create table ls_private.offline_intake(
 customer_id uuid primary key references public.ls_customers(id),policy_version uuid not null,
 actor uuid not null references auth.users(id),receipt_reference text not null check(char_length(trim(receipt_reference)) between 3 and 120),
 recorded_at timestamptz not null default now(),withdrawn_at timestamptz
);
create table ls_private.offline_intake_history(
 id uuid primary key default gen_random_uuid(),customer_id uuid not null references public.ls_customers(id),
 policy_version uuid not null,actor uuid not null references auth.users(id),receipt_reference text not null,
 action text not null check(action in('record','withdraw')),recorded_at timestamptz not null default now()
);
alter table ls_private.offline_intake enable row level security;
alter table ls_private.offline_intake_history enable row level security;
revoke all on ls_private.offline_intake,ls_private.offline_intake_history from public,anon,authenticated;
create function ls_private.offline_ready(c uuid) returns boolean language sql stable set search_path='' as $$
 select exists(select 1 from public.ls_customers u join ls_private.offline_intake i on i.customer_id=u.id join ls_private.intake_policy p on p.version=i.policy_version
 where u.id=c and u.user_id is null and i.withdrawn_at is null)
$$;
revoke all on function ls_private.offline_ready(uuid) from public,anon,authenticated;
create function public.ls_admin_offline_intake(p_customer uuid,p_action text,p_payload jsonb default '{}') returns jsonb language plpgsql security definer set search_path='' as $$
declare pol ls_private.intake_policy%rowtype; prior ls_private.offline_intake%rowtype; ref text;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('booking');perform ls_private.lock_studio();
 if not exists(select 1 from public.ls_customers where id=p_customer and user_id is null) then raise exception 'Offline contact required';end if;
 select * into pol from ls_private.intake_policy where id;
 select * into prior from ls_private.offline_intake where customer_id=p_customer;
 if p_action='read' then return jsonb_build_object('configured',pol.version is not null,'version',pol.version,'terms',pol.terms,'privacy_notice',pol.privacy_notice,'ready',ls_private.offline_ready(p_customer));end if;
 if p_action='record' then
 perform ls_private.phase04_write_ready();
 if pol.version is null or p_payload->>'version' is distinct from pol.version::text or pol.responsible<>auth.uid() then raise exception 'Current responsible professional required' using errcode='42501';end if;
 if p_payload->>'identity_verified' is distinct from 'true' or p_payload->>'age_confirmed' is distinct from 'true' or p_payload->>'terms_acknowledged' is distinct from 'true' or p_payload->>'privacy_acknowledged' is distinct from 'true' or p_payload->>'risk_acknowledged' is distinct from 'true' or p_payload->>'health_consent' is distinct from 'true' or p_payload->>'safety_reviewed' is distinct from 'true' then raise exception 'Explicit documented customer consent and professional review required' using errcode='42501';end if;
 ref:=trim(coalesce(p_payload->>'receipt_reference',''));
 insert into ls_private.offline_intake(customer_id,policy_version,actor,receipt_reference) values(p_customer,pol.version,auth.uid(),ref)
 on conflict(customer_id) do update set policy_version=excluded.policy_version,actor=excluded.actor,receipt_reference=excluded.receipt_reference,recorded_at=now(),withdrawn_at=null;
 insert into ls_private.offline_intake_history(customer_id,policy_version,actor,receipt_reference,action) values(p_customer,pol.version,auth.uid(),ref,'record');
 elsif p_action='withdraw' then
 if prior.customer_id is null or prior.withdrawn_at is not null then raise exception 'Consent unavailable';end if;
 update ls_private.offline_intake set withdrawn_at=now() where customer_id=p_customer;
 insert into ls_private.offline_intake_history(customer_id,policy_version,actor,receipt_reference,action) values(p_customer,prior.policy_version,auth.uid(),prior.receipt_reference,'withdraw');
 else raise exception 'Invalid offline operation';end if;
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'offline_intake_'||p_action,p_customer);
 return jsonb_build_object('ok',true,'ready',ls_private.offline_ready(p_customer));
end $$;
revoke all on function public.ls_admin_offline_intake(uuid,text,jsonb) from public,anon,authenticated;
grant execute on function public.ls_admin_offline_intake(uuid,text,jsonb) to authenticated;

create or replace function ls_private.require_intake(c uuid) returns void language plpgsql stable set search_path='' as $$
declare linked_user uuid;
begin
 select u.user_id into linked_user from public.ls_customers u join auth.users au on au.id=u.user_id join ls_private.intake i on i.customer_id=u.id join ls_private.intake_policy p on p.version=i.policy_version
 where u.id=c and au.email_confirmed_at is not null and i.withdrawn_at is null and (i.answer='no' or i.reviewed);
 if linked_user is null and ls_private.is_admin() and ls_private.offline_ready(c) then return;end if;
 if linked_user is null then raise exception 'Verified customer and current intake required' using errcode='42501';end if;
 perform ls_private.require_account_acceptance(linked_user);
end $$;
create or replace function public.ls_booking_clients() returns jsonb language plpgsql security definer set search_path='' as $$
begin perform ls_private.require_admin();perform ls_private.require_feature('admin');
 return (select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'name',c.full_name||case when c.user_id is null then ' (offline)' else '' end,'legacy_lines',(select coalesce(jsonb_agg(jsonb_build_object('id',l.id,'service',l.service_name)),'[]') from public.ls_plan_lines l join public.ls_plans p on p.id=l.plan_id where p.customer_id=c.id and p.claimed and not p.refunded and p.valid_until>=ls_private.local_day() and l.service_id='alongamento' and ls_private.plan_received(p.id)=p.agreed_cents and (ls_private.line_balance(l.id)->>'available')::integer>0))),'[]') from public.ls_customers c left join auth.users u on u.id=c.user_id where u.email_confirmed_at is not null or ls_private.offline_ready(c.id));
end$$;
notify pgrst,'reload schema';
commit;
