begin;
-- Delivery remains OFF until sender, consent and provider idempotency are approved.
-- Service-only queue contract; no destination addresses or sensitive content returned.
alter table ls_private.notification_settings add column delivery_enabled boolean not null default false;
alter table ls_private.booking_outbox add column lease_token uuid, add column lease_until timestamptz,
 add column retry_at timestamptz, add column delivered_at timestamptz;
create index ls_outbox_retry_idx on ls_private.booking_outbox(state,scheduled_for,retry_at,lease_until);
create function public.ls_notification_claim(p_limit integer default 10) returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 if auth.jwt()->>'role' is distinct from 'service_role' then raise exception 'Service only' using errcode='42501';end if;
 if p_limit is null or p_limit not between 1 and 25 then raise exception 'Invalid batch size';end if;
 if not exists(select 1 from ls_private.notification_settings where id and delivery_enabled) then return '[]';end if;
 -- Expired lease may represent a failed attempt. Stable event ID is the provider deduplication key.
 update ls_private.booking_outbox set state='failed',last_error_class='attempt_limit',lease_token=null,lease_until=null
 where state='awaiting_provider' and attempts>=5 and (lease_until is null or lease_until<=now());
 with picked as (
 select e.id from ls_private.booking_outbox e
 where e.state='awaiting_provider' and e.scheduled_for<=now() and coalesce(e.retry_at,e.scheduled_for)<=now() and (e.lease_until is null or e.lease_until<=now()) and e.attempts<5
 order by e.scheduled_for,e.id limit p_limit for update skip locked
 ),claimed as (
 update ls_private.booking_outbox e set lease_token=gen_random_uuid(),lease_until=now()+interval '2 minutes',attempts=e.attempts+1 from picked p where e.id=p.id
 returning e.id,e.booking_id,e.kind,e.revision,e.lease_token,e.lease_until,e.attempts
 ) select coalesce(jsonb_agg(to_jsonb(c)),'[]') into result from claimed c;
 return result;
end $$;
create function public.ls_notification_settle(p_id uuid,p_lease uuid,p_outcome text,p_error text default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare e ls_private.booking_outbox%rowtype;
begin
 if auth.jwt()->>'role' is distinct from 'service_role' then raise exception 'Service only' using errcode='42501';end if;
 if p_outcome is null or p_outcome not in('sent','retry','failed') or (p_error is not null and p_error not in('timeout','rate_limit','provider_unavailable','provider_rejected','invalid_destination')) then raise exception 'Invalid outcome';end if;
 select * into e from ls_private.booking_outbox where id=p_id for update;
 if not found or p_lease is null or e.lease_token is distinct from p_lease then raise exception 'Lease unavailable' using errcode='23505';end if;
 if e.state='sent' and p_outcome='sent' then return jsonb_build_object('ok',true,'state','sent');end if;
 if e.state<>'awaiting_provider' or e.lease_until<=now() then raise exception 'Lease obsolete' using errcode='23505';end if;
 if p_outcome='sent' then update ls_private.booking_outbox set state='sent',delivered_at=now(),last_error_class=null,lease_until=null where id=e.id;
 elsif p_outcome='failed' or e.attempts>=5 then update ls_private.booking_outbox set state='failed',last_error_class=coalesce(p_error,'provider_rejected'),lease_token=null,lease_until=null where id=e.id;
 else update ls_private.booking_outbox set retry_at=now()+make_interval(secs=>least(3600,60*(2^(e.attempts-1))::integer)),last_error_class=coalesce(p_error,'provider_unavailable'),lease_token=null,lease_until=null where id=e.id;
 end if;
 return jsonb_build_object('ok',true,'state',(select state from ls_private.booking_outbox where id=e.id));
end $$;
create or replace function public.ls_admin_outbox() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 return jsonb_build_object('delivery_enabled',(select delivery_enabled from ls_private.notification_settings where id),'reminder_lead_minutes',(select reminder_lead_minutes from ls_private.notification_settings where id),
 'awaiting',(select count(*) from ls_private.booking_outbox where state='awaiting_provider'),
 'events',(select coalesce(jsonb_agg(to_jsonb(e) order by e.created_at desc),'[]') from
 (select id,booking_id,kind,state,scheduled_for,created_at,attempts,last_error_class,retry_at,delivered_at from ls_private.booking_outbox order by created_at desc limit 100)e));
end $$;
revoke all on function public.ls_notification_claim(integer),public.ls_notification_settle(uuid,uuid,text,text) from public,anon,authenticated;
grant execute on function public.ls_notification_claim(integer),public.ls_notification_settle(uuid,uuid,text,text) to service_role;
notify pgrst,'reload schema';
commit;
