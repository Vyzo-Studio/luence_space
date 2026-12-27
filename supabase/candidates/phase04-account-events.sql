-- Versioned ordinary account acceptance and internal notification/outbox infrastructure.
-- No legal terms, reminder timing, sender, credential or external message is fabricated.
begin;
create table ls_private.account_terms_versions(
 version uuid primary key default gen_random_uuid(),terms text not null check(char_length(terms) between 30 and 12000),
 privacy_notice text not null check(char_length(privacy_notice) between 30 and 12000),
 approved_by uuid not null references auth.users(id),approved_at timestamptz not null default now()
);
create table ls_private.account_terms_current(id boolean primary key default true check(id),version uuid not null references ls_private.account_terms_versions(version));
create table ls_private.account_acceptances(
 user_id uuid not null references auth.users(id),version uuid not null references ls_private.account_terms_versions(version),
 accepted_at timestamptz not null default now(), primary key(user_id,version)
);
alter table ls_private.account_terms_versions enable row level security;
alter table ls_private.account_terms_current enable row level security;
alter table ls_private.account_acceptances enable row level security;
revoke all on ls_private.account_terms_versions,ls_private.account_terms_current,ls_private.account_acceptances from public,anon,authenticated;

create function public.ls_account_terms() returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce((select jsonb_build_object('configured',true,'version',v.version,'terms',v.terms,'privacy_notice',v.privacy_notice,
 'accepted',auth.uid() is not null and exists(select 1 from ls_private.account_acceptances a where a.user_id=auth.uid() and a.version=v.version))
 from ls_private.account_terms_current c join ls_private.account_terms_versions v on v.version=c.version where c.id),
 jsonb_build_object('configured',false,'accepted',false))
$$;
create function public.ls_account_terms_accept(p_version uuid) returns jsonb language plpgsql security definer set search_path='' as $$
begin
 perform ls_private.require_feature('account');perform ls_private.lock_studio();
 if auth.uid() is null or not exists(select 1 from auth.users where id=auth.uid() and email_confirmed_at is not null) then raise exception 'Verified account required' using errcode='42501';end if;
 if not exists(select 1 from ls_private.account_terms_current where id and version=p_version) then raise exception 'Account policy changed' using errcode='23505';end if;
 insert into ls_private.account_acceptances(user_id,version) values(auth.uid(),p_version) on conflict do nothing;
 return jsonb_build_object('ok',true,'version',p_version);
end $$;
create function public.ls_admin_account_terms(p_terms text,p_privacy text,p_confirmed boolean) returns jsonb language plpgsql security definer set search_path='' as $$
declare v uuid;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.lock_studio();
 if p_confirmed is distinct from true or not exists(select 1 from public.ls_business_settings where id and confirmed) then raise exception 'Business information and explicit legal approval required';end if;
 select c.version into v from ls_private.account_terms_current c join ls_private.account_terms_versions t on t.version=c.version where c.id and t.terms=trim(p_terms) and t.privacy_notice=trim(p_privacy);
 if found then return jsonb_build_object('ok',true,'version',v);end if;
 insert into ls_private.account_terms_versions(terms,privacy_notice,approved_by) values(trim(p_terms),trim(p_privacy),auth.uid()) returning version into v;
 insert into ls_private.account_terms_current(id,version) values(true,v) on conflict(id) do update set version=excluded.version;
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'phase04_account_terms_publish',v);
 return jsonb_build_object('ok',true,'version',v);
end $$;
create function ls_private.require_account_acceptance(p_user uuid) returns void language plpgsql stable set search_path='' as $$
begin
 if exists(select 1 from ls_private.account_terms_current c where c.id and not exists(select 1 from ls_private.account_acceptances a where a.version=c.version and a.user_id=p_user)) then raise exception 'Current account terms required' using errcode='42501';end if;
end $$;
revoke all on function ls_private.require_account_acceptance(uuid) from public,anon,authenticated;
-- Existing profiles remain usable while no approved account terms exist. Once published,
-- all account operations require explicit versioned acceptance, independent of health intake.
create or replace function ls_private.customer() returns uuid language plpgsql security definer set search_path='' as $$
declare c uuid; n text; p text;
begin
 perform ls_private.require_feature('account');
 if auth.uid() is null or not exists(select 1 from auth.users where id=auth.uid() and email_confirmed_at is not null) then raise exception 'Verified account required' using errcode='42501';end if;
 perform ls_private.require_account_acceptance(auth.uid());
 select id into c from public.ls_customers where user_id=auth.uid();
 if c is not null then return c;end if;
 select raw_user_meta_data->>'full_name',raw_user_meta_data->>'phone' into n,p from auth.users where id=auth.uid();
 if n is null or p is null then raise exception 'Profile requires secure reconciliation';end if;
 insert into public.ls_customers(user_id,full_name,phone) values(auth.uid(),n,p) on conflict(user_id) do nothing;
 select id into c from public.ls_customers where user_id=auth.uid();return c;
end $$;
-- Preserve original intake checks and require current ordinary terms separately for
-- already verified customers when approved account terms have been published.
create or replace function ls_private.require_intake(c uuid) returns void language plpgsql stable set search_path='' as $$
declare linked_user uuid;
begin
 select u.user_id into linked_user from public.ls_customers u join auth.users au on au.id=u.user_id join ls_private.intake i on i.customer_id=u.id join ls_private.intake_policy p on p.version=i.policy_version
 where u.id=c and au.email_confirmed_at is not null and i.withdrawn_at is null and (i.answer='no' or i.reviewed);
 if linked_user is null then raise exception 'Verified customer and current intake required' using errcode='42501';end if;
 perform ls_private.require_account_acceptance(linked_user);
end $$;
revoke all on function public.ls_account_terms(),public.ls_account_terms_accept(uuid),public.ls_admin_account_terms(text,text,boolean) from public,anon,authenticated;
grant execute on function public.ls_account_terms() to anon,authenticated;
grant execute on function public.ls_account_terms_accept(uuid),public.ls_admin_account_terms(text,text,boolean) to authenticated;

-- Queue events never contain credentials, delivery addresses, health data or free-text notes.
-- External delivery is NOT enabled. Explicit provider and consent decisions are required.
create table ls_private.notification_settings(
 id boolean primary key default true check(id), reminder_lead_minutes integer check(reminder_lead_minutes between 1 and 10080)
);
insert into ls_private.notification_settings(id) values(true);
alter table ls_private.notification_settings enable row level security;
revoke all on ls_private.notification_settings from public,anon,authenticated;
create table ls_private.booking_event_revisions(
 booking_id uuid primary key references public.ls_bookings(id),revision bigint not null check(revision>0)
);
create table ls_private.booking_outbox(
 id uuid primary key default gen_random_uuid(),booking_id uuid not null references public.ls_bookings(id),revision bigint not null,
 kind text not null check(kind in('admin_new','confirmation','cancellation','reschedule','reminder')),
 state text not null default 'awaiting_provider' check(state in('awaiting_provider','obsolete','sent','failed')),
 scheduled_for timestamptz not null default now(),created_at timestamptz not null default now(),
 attempts integer not null default 0 check(attempts>=0),last_error_class text,
 unique(booking_id,revision,kind)
);
alter table ls_private.booking_event_revisions enable row level security;
alter table ls_private.booking_outbox enable row level security;
revoke all on ls_private.booking_event_revisions,ls_private.booking_outbox from public,anon,authenticated;
create index ls_booking_outbox_state_due_idx on ls_private.booking_outbox(state,scheduled_for);
create index ls_booking_outbox_booking_idx on ls_private.booking_outbox(booking_id,revision);
create function ls_private.refresh_booking_reminder(p_booking uuid) returns void language plpgsql set search_path='' as $$
declare b public.ls_bookings%rowtype;lead_minutes integer;due timestamptz;rev bigint;
begin
 select * into b from public.ls_bookings where id=p_booking;
 select reminder_lead_minutes into lead_minutes from ls_private.notification_settings where id;
 if b.status is distinct from 'confirmed' or b.customer_id is null or lead_minutes is null or
   (b.day+b.start_time) at time zone 'America/Sao_Paulo'<=now() or not exists(select 1 from public.ls_customer_settings c where c.customer_id=b.customer_id and c.reminders) then
  update ls_private.booking_outbox set state='obsolete' where booking_id=p_booking and kind='reminder' and state='awaiting_provider';return;
 end if;
 due:=((b.day+b.start_time) at time zone 'America/Sao_Paulo')-make_interval(mins=>lead_minutes);
 if exists(select 1 from ls_private.booking_outbox where booking_id=p_booking and kind='reminder' and state='awaiting_provider' and scheduled_for=due) then return;end if;
 update ls_private.booking_outbox set state='obsolete' where booking_id=p_booking and kind='reminder' and state='awaiting_provider';
 insert into ls_private.booking_event_revisions(booking_id,revision) values(p_booking,1)
 on conflict(booking_id) do update set revision=ls_private.booking_event_revisions.revision+1 returning revision into rev;
 insert into ls_private.booking_outbox(booking_id,revision,kind,scheduled_for) values(p_booking,rev,'reminder',due) on conflict do nothing;
end $$;
revoke all on function ls_private.refresh_booking_reminder(uuid) from public,anon,authenticated;
create function ls_private.refresh_customer_reminders() returns trigger language plpgsql set search_path='' as $$
declare b_id uuid;
begin
 for b_id in select b.id from public.ls_bookings b where b.customer_id=new.customer_id and b.status='confirmed' and (b.day+b.start_time) at time zone 'America/Sao_Paulo'>now() loop
  perform ls_private.refresh_booking_reminder(b_id);
 end loop;return new;
end $$;
revoke all on function ls_private.refresh_customer_reminders() from public,anon,authenticated;
create trigger ls_phase04_customer_reminders after insert or update of reminders on public.ls_customer_settings
 for each row execute function ls_private.refresh_customer_reminders();
create function ls_private.booking_event() returns trigger language plpgsql set search_path='' as $$
declare rev bigint; event_kinds text[]:='{}'; k text; was_live boolean:=false; moved boolean:=false; title text; body text; live boolean:=new.status in('pending','confirmed');
begin
 if tg_op='UPDATE' then
  was_live:=old.status in('pending','confirmed');
  moved:=was_live and live and (old.day,old.start_time,old.end_time) is distinct from (new.day,new.start_time,new.end_time);
 end if;
 if live and not was_live then event_kinds:=array_append(event_kinds,'admin_new');end if;
 if new.status='confirmed' and (not was_live or (tg_op='UPDATE' and old.status='pending')) then event_kinds:=array_append(event_kinds,'confirmation');end if;
 if tg_op='UPDATE' and new.status='cancelled' and was_live then event_kinds:=array_append(event_kinds,'cancellation');end if;
 if moved then event_kinds:=array_append(event_kinds,'reschedule');end if;
 if moved or not live then
  update ls_private.booking_outbox set state='obsolete' where booking_id=new.id and state='awaiting_provider' and kind in('confirmation','reschedule','reminder');
  if new.customer_id is not null then update public.ls_notices set body='Este lembrete deixou de refletir o horário atual. Consulte os seus agendamentos.',read_at=coalesce(read_at,now()) where customer_id=new.customer_id and dedupe='appointment:'||new.id::text;end if;
 end if;
 if cardinality(event_kinds)=0 then perform ls_private.refresh_booking_reminder(new.id);return new;end if;
 insert into ls_private.booking_event_revisions(booking_id,revision) values(new.id,1)
 on conflict(booking_id) do update set revision=ls_private.booking_event_revisions.revision+1 returning revision into rev;
 foreach k in array event_kinds loop
  insert into ls_private.booking_outbox(booking_id,revision,kind) values(new.id,rev,k) on conflict do nothing;
  if new.customer_id is not null and k<>'admin_new' then
   title:=case k when 'confirmation' then 'Atendimento confirmado' when 'cancellation' then 'Atendimento cancelado' else 'Atendimento remarcado' end;
   body:=new.service_name||' · '||to_char(new.day,'DD/MM/YYYY')||' às '||to_char(new.start_time,'HH24:MI')||'. Consulte sua conta para os detalhes.';
   insert into public.ls_notices(customer_id,dedupe,title,body) values(new.customer_id,'phase04:'||new.id::text||':'||rev::text||':'||k,title,body) on conflict(customer_id,dedupe) do nothing;
  end if;
 end loop;
 perform ls_private.refresh_booking_reminder(new.id);return new;
end $$;
revoke all on function ls_private.booking_event() from public,anon,authenticated;
create trigger ls_phase04_booking_event after insert or update of status,day,start_time,end_time on public.ls_bookings
 for each row execute function ls_private.booking_event();

create function public.ls_admin_outbox() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 return jsonb_build_object('delivery_enabled',false,'reminder_lead_minutes',(select reminder_lead_minutes from ls_private.notification_settings where id),
 'awaiting',(select count(*) from ls_private.booking_outbox where state='awaiting_provider'),
 'events',(select coalesce(jsonb_agg(to_jsonb(e) order by e.created_at desc),'[]') from
 (select id,booking_id,kind,state,scheduled_for,created_at,attempts,last_error_class from ls_private.booking_outbox order by created_at desc limit 100)e));
end $$;
create function public.ls_admin_outbox_config(p_lead_minutes integer) returns jsonb language plpgsql security definer set search_path='' as $$
declare bid uuid;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.lock_studio();
 if p_lead_minutes is not null and p_lead_minutes not between 1 and 10080 then raise exception 'Invalid reminder timing';end if;
 update ls_private.notification_settings set reminder_lead_minutes=p_lead_minutes where id;
 for bid in select b.id from public.ls_bookings b where b.status='confirmed' and (b.day+b.start_time) at time zone 'America/Sao_Paulo'>now() loop
  perform ls_private.refresh_booking_reminder(bid);
 end loop;
 insert into public.ls_audit(actor,action) values(auth.uid(),'phase04_reminder_config');
 return jsonb_build_object('ok',true);
end $$;
revoke all on function public.ls_admin_outbox_config(integer) from public,anon,authenticated;
grant execute on function public.ls_admin_outbox_config(integer) to authenticated;
revoke all on function public.ls_admin_outbox() from public,anon,authenticated;
grant execute on function public.ls_admin_outbox() to authenticated;

-- CRM operations remain in the administrative security boundary. No health
-- answers/restrictions are included in the generic customer record.
create table ls_private.customer_staff_notes(
 customer_id uuid primary key references public.ls_customers(id),
 note text not null check(char_length(note)<=1000),actor uuid not null references auth.users(id),
 updated_at timestamptz not null default now()
);
alter table ls_private.customer_staff_notes enable row level security;
revoke all on ls_private.customer_staff_notes from public,anon,authenticated;
create function public.ls_admin_customer_note(p_customer uuid,p_note text) returns jsonb
language plpgsql security definer set search_path='' as $$
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 if p_note is null or char_length(p_note)>1000 or not exists(select 1 from public.ls_customers where id=p_customer) then raise exception 'Invalid customer note';end if;
 insert into ls_private.customer_staff_notes(customer_id,note,actor) values(p_customer,trim(p_note),auth.uid())
 on conflict(customer_id) do update set note=excluded.note,actor=excluded.actor,updated_at=now();
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'phase04_customer_note',p_customer);
 return jsonb_build_object('ok',true);
end $$;
create function public.ls_admin_customers_filtered(p_search text default '',p_page integer default 0,p_size integer default 25,
 p_filter text default 'all',p_from date default null,p_to date default null) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare q text:=trim(coalesce(p_search,''));out jsonb;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 if p_filter is null or p_filter not in('all','linked','offline','returning','upcoming','completed','cancelled','no_show') or
 p_page is null or p_size is null or p_page not between 0 and 10000 or p_size not between 1 and 100 or char_length(q)>160 or
 (p_from is not null and p_to is not null and p_from>p_to) then raise exception 'Invalid customer filter';end if;
 with customers as (
 select c.id,c.full_name,c.phone,c.created_at,c.user_id is not null linked,
 (select count(*) from public.ls_bookings b where b.customer_id=c.id and b.status='completed') completed
 from public.ls_customers c
 where (q='' or strpos(lower(c.full_name),lower(q))>0 or strpos(c.phone,q)>0)
 and (p_from is null or (c.created_at at time zone 'America/Sao_Paulo')::date>=p_from)
 and (p_to is null or (c.created_at at time zone 'America/Sao_Paulo')::date<=p_to)
 and (p_filter not in('linked','offline') or (p_filter='linked')=(c.user_id is not null))
 and (p_filter not in('upcoming','completed','cancelled','no_show') or exists(select 1 from public.ls_bookings b where b.customer_id=c.id and
 (b.status=p_filter or p_filter='upcoming' and b.status in('pending','confirmed') and (b.day+b.start_time) at time zone 'America/Sao_Paulo'>now())))
 ),filtered as (select * from customers where p_filter<>'returning' or completed>=2)
 select jsonb_build_object('total',(select count(*) from filtered),'page',p_page,'size',p_size,'rows',
 (select coalesce(jsonb_agg(to_jsonb(r) order by r.full_name,r.id),'[]') from (select * from filtered order by full_name,id limit p_size offset p_page::bigint*p_size) r)) into out;
 return out;
end $$;
create or replace function public.ls_admin_customer_detail(p_id uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 if not exists(select 1 from public.ls_customers where id=p_id) then raise exception 'Customer not found';end if;
 return jsonb_build_object('customer',(select to_jsonb(c)-'user_id'||jsonb_build_object('linked',c.user_id is not null) from public.ls_customers c where id=p_id),
 'staff_note',(select n.note from ls_private.customer_staff_notes n where n.customer_id=p_id),
 'customer_preferences',(select to_jsonb(s)-'customer_id' from public.ls_customer_settings s where s.customer_id=p_id),
 'account_acceptance',(select jsonb_build_object('version',a.version,'accepted_at',a.accepted_at,'current',a.version=v.version) from ls_private.account_acceptances a join public.ls_customers c on c.user_id=a.user_id left join ls_private.account_terms_current v on v.id where c.id=p_id order by a.accepted_at desc limit 1),
 'safety_review',(select jsonb_build_object('version',i.policy_version,'current',i.policy_version=p.version,'reviewed',i.reviewed,'withdrawn',i.withdrawn_at is not null,'updated_at',i.updated_at) from ls_private.intake i cross join ls_private.intake_policy p where i.customer_id=p_id and p.responsible=auth.uid()),
 'privacy_pending',(select count(*) from public.ls_privacy_requests q where q.customer_id=p_id and q.status='pending'),
 'bookings',(select coalesce(jsonb_agg(to_jsonb(k)-'phone'-'request_id' order by k.day desc,k.start_time desc),'[]') from (select * from public.ls_bookings where customer_id=p_id and status<>'held' order by day desc,start_time desc limit 100) k),
 'plans',(select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'title',p.title,'agreed_cents',p.agreed_cents) order by p.created_at desc),'[]') from public.ls_plans p where p.customer_id=p_id));
end $$;
revoke all on function public.ls_admin_customer_note(uuid,text),public.ls_admin_customers_filtered(text,integer,integer,text,date,date) from public,anon,authenticated;
grant execute on function public.ls_admin_customer_note(uuid,text),public.ls_admin_customers_filtered(text,integer,integer,text,date,date) to authenticated;

-- Return the actual reserved snapshot, not a mutable catalogue estimate.
-- Same authentication, locking, ownership and legacy credit release as ls_hold.
create or replace function public.ls_hold(p_payload jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare c uuid; customer public.ls_customers%rowtype; old public.ls_bookings%rowtype; b public.ls_bookings%rowtype; result jsonb;
begin
 c:=ls_private.customer();perform ls_private.lock_studio();perform ls_private.expire_holds();
 select * into customer from public.ls_customers where id=c;
 for old in select * from public.ls_bookings where customer_id=c and status='held' and request_id<>(p_payload->>'request_id')::uuid for update loop
  update public.ls_bookings set status='cancelled' where id=old.id;
  if old.plan_line_id is not null then insert into public.ls_credit_events(line_id,booking_id,kind) values(old.plan_line_id,old.id,'release');end if;
 end loop;
 result:=ls_private.make_booking(p_payload||jsonb_build_object('hold_only',true,'customer_name',customer.full_name,'phone',customer.phone,'note',''),c,false);
 select * into b from public.ls_bookings where id=(result->>'id')::uuid and customer_id=c;
 if not found or b.status<>'held' or b.expires_at<=now() then raise exception 'Hold unavailable' using errcode='23505';end if;
 return result||jsonb_build_object('expires_at',b.expires_at,'service_name',b.service_name,'price_cents',b.price_cents,'duration_minutes',b.duration_minutes,'day',b.day,'start_time',to_char(b.start_time,'HH24:MI'),'end_time',to_char(b.end_time,'HH24:MI'),'plan_credit',b.plan_line_id is not null);
end $$;
revoke all on function public.ls_hold(jsonb) from public,anon,authenticated;
grant execute on function public.ls_hold(jsonb) to authenticated;

notify pgrst,'reload schema';
commit;
