begin;
-- Delivery is explicitly opt-in in configuration, with no retroactive sends.
alter table ls_private.notification_settings add column delivery_started_at timestamptz, add column administrative_recipient uuid references auth.users(id);
alter table ls_private.booking_outbox add column first_dispatch_at timestamptz, add column dispatch_payload jsonb;
create function public.ls_notification_context(p_id uuid,p_lease uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare e ls_private.booking_outbox%rowtype; b public.ls_bookings%rowtype; settings ls_private.notification_settings%rowtype; recipient text; payload jsonb; subject text;
begin
 if auth.jwt()->>'role' is distinct from 'service_role' then raise exception 'Service only' using errcode='42501';end if;
 select * into settings from ls_private.notification_settings where id;
 select * into e from ls_private.booking_outbox where id=p_id and state='awaiting_provider' and lease_token=p_lease and lease_until>now() for update;
 if e.id is null then return jsonb_build_object('eligible',false,'obsolete',true);end if;
 if not settings.delivery_enabled or settings.delivery_started_at is null or e.created_at<settings.delivery_started_at
 or (e.first_dispatch_at is not null and now()-e.first_dispatch_at>=interval '23 hours') then return jsonb_build_object('eligible',false);end if;
 select * into b from public.ls_bookings where id=e.booking_id;
 if e.kind='admin_new' then
 select u.email into recipient from auth.users u join public.luence_admin_users a on a.user_id=u.id where u.id=settings.administrative_recipient and u.email_confirmed_at is not null;
 elsif b.customer_id is not null then
 select u.email into recipient from public.ls_customers c join auth.users u on u.id=c.user_id where c.id=b.customer_id and u.email_confirmed_at is not null;
 if e.kind='reminder' and (b.status<>'confirmed' or (b.day+b.start_time) at time zone 'America/Sao_Paulo'<=now() or not exists(select 1 from public.ls_customer_settings c where c.customer_id=b.customer_id and c.reminders)) then return jsonb_build_object('eligible',false);end if;
 end if;
 if recipient is null or (e.kind='cancellation' and b.status<>'cancelled') or (e.kind in('confirmation','reminder') and b.status<>'confirmed') or (e.kind in('admin_new','reschedule') and b.status not in('pending','confirmed')) then return jsonb_build_object('eligible',false);end if;
 if e.dispatch_payload is not null then
 -- Never redirect a retry to a changed email address.
 if e.dispatch_payload->>'recipient' is distinct from recipient then return jsonb_build_object('eligible',false);end if;
 return e.dispatch_payload||jsonb_build_object('eligible',true);
 end if;
 subject:=case e.kind when 'admin_new' then 'Novo atendimento' when 'confirmation' then 'Atendimento confirmado' when 'cancellation' then 'Atendimento cancelado' when 'reschedule' then 'Atendimento remarcado' else 'Lembrete de atendimento' end;
 -- Do not include questionário, health information, phone, price or notes in external messages.
 payload:=jsonb_build_object('recipient',recipient,'subject',subject||' | Luence Space','body',subject||'. Data: '||to_char(b.day,'DD/MM/YYYY')||' às '||to_char(b.start_time,'HH24:MI')||' (Brasília). Consulte sua conta para detalhes: https://vyzo-studio.github.io/luence_space/#conta','event_id',e.id);
 update ls_private.booking_outbox set first_dispatch_at=now(),dispatch_payload=payload where id=e.id;
 return payload||jsonb_build_object('eligible',true);
end $$;
revoke all on function public.ls_notification_context(uuid,uuid) from public,anon,authenticated;
grant execute on function public.ls_notification_context(uuid,uuid) to service_role;
notify pgrst,'reload schema';
commit;
