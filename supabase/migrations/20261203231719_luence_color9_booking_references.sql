-- Preserve color references without changing price, credit or booking logic.
create table luence_membership_private.color9_booking_refs(
 booking_id uuid primary key references public.luence_bookings(id) on delete cascade,
 color_id uuid not null references luence_membership_private.color7_entries(id),
 snapshot jsonb not null, created_at timestamptz not null default now()
);
create index color9_booking_refs_color_idx on luence_membership_private.color9_booking_refs(color_id);
alter table luence_membership_private.color9_booking_refs enable row level security;
revoke all on luence_membership_private.color9_booking_refs from public,anon,authenticated;
create function luence_membership_private.color9_booking_snapshot(p_color_id uuid) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare e luence_membership_private.color7_entries%rowtype; c text;
begin
 select * into e from luence_membership_private.color7_entries where id=p_color_id for share;
 if not found or e.published is null or (e.published->>'visible')::boolean is distinct from true or (e.published->>'archived')::boolean is distinct from false then
  raise exception 'Tonalidade indisponível. Escolha outra ou remova a referência.';
 end if;
 select published_code into c from luence_membership_private.color9_review where color_id=e.id;
 return jsonb_build_object('id',e.id,'title',e.published->>'title','brand',e.published->>'brand','collection',e.published->>'collection','code',c,'version',e.published_version);
end;$$;
revoke all on function luence_membership_private.color9_booking_snapshot(uuid) from public,anon,authenticated;
create function public.luence_color9_book_guest(p_customer_name text,p_customer_phone text,p_service_id text,p_booking_date date,p_booking_time time,p_color_id uuid) returns uuid
language plpgsql security definer set search_path='' as $$
declare snap jsonb; bid uuid;
begin
 snap:=luence_membership_private.color9_booking_snapshot(p_color_id);
 bid:=public.luence_create_booking_request(p_customer_name,p_customer_phone,p_service_id,p_booking_date,p_booking_time);
 insert into luence_membership_private.color9_booking_refs(booking_id,color_id,snapshot) values(bid,p_color_id,snap);
 return bid;
end;$$;
revoke all on function public.luence_color9_book_guest(text,text,text,date,time,uuid) from public,anon,authenticated;
grant execute on function public.luence_color9_book_guest(text,text,text,date,time,uuid) to anon,authenticated;
create function public.luence_color9_book_member(p_request_id uuid,p_contract_id uuid,p_service_id text,p_date date,p_time time,p_color_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare snap jsonb; j jsonb; old_bid uuid; bid uuid; ref uuid;
begin
 perform luence_membership_private.customer_id();
 if p_request_id is null or p_color_id is null then raise exception 'Referência inválida.';end if;
 perform pg_advisory_xact_lock(hashtextextended('luence-membership-book|'||p_request_id::text,0));
 select booking_id into old_bid from luence_membership_private.booking_links where request_id=p_request_id;
 if found then
  j:=public.luence_membership_book(p_request_id,p_contract_id,p_service_id,p_date,p_time);
  select color_id into ref from luence_membership_private.color9_booking_refs where booking_id=old_bid;
  if ref is distinct from p_color_id then raise exception 'Referência reutilizada.';end if;
  return j;
 end if;
 snap:=luence_membership_private.color9_booking_snapshot(p_color_id);
 j:=public.luence_membership_book(p_request_id,p_contract_id,p_service_id,p_date,p_time);
 bid:=(j->>'id')::uuid;
 insert into luence_membership_private.color9_booking_refs(booking_id,color_id,snapshot) values(bid,p_color_id,snap);
 return luence_membership_private.booking_json(bid);
end;$$;
revoke all on function public.luence_color9_book_member(uuid,uuid,text,date,time,uuid) from public,anon,authenticated;
grant execute on function public.luence_color9_book_member(uuid,uuid,text,date,time,uuid) to authenticated;
CREATE OR REPLACE FUNCTION luence_membership_private.booking_json(p_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
 select jsonb_build_object('id',b.id,'service_id',b.service_id,'service_name',b.service_name,'booking_date',b.booking_date,'booking_time',b.booking_time,'duration_minutes',b.duration_minutes,'status',case when b.status='pending' and b.expires_at<=now() then 'expired' else b.status end,'expires_at',b.expires_at,'service_amount_cents',b.service_amount_cents,'original_price_cents',l.service_price_cents,'payment_status',b.payment_status,'contract_id',l.contract_id,'plan_name',c.plan_name,'color_reference',(select x.snapshot from luence_membership_private.color9_booking_refs x where x.booking_id=b.id),'credit_state',case when b.status='pending' and b.expires_at<=now() then 'released' else l.state end) from public.luence_bookings b join luence_membership_private.booking_links l on l.booking_id=b.id left join luence_membership_private.contracts c on c.id=l.contract_id where b.id=p_id;
$function$;
CREATE OR REPLACE FUNCTION public.luence_admin3_appointments(p_start date, p_end date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 perform luence_membership_private.require_admin();
 if p_start is null or p_end is null or p_end<p_start or p_end-p_start>31 then raise exception 'Período inválido.';end if;
 perform public.luence_expire_pending();
 return coalesce((select jsonb_agg(to_jsonb(q) order by q.booking_date,q.booking_time) from (
 select b.id,b.customer_name,b.customer_phone,b.payment_method,b.service_name,b.booking_date,b.booking_time,b.duration_minutes,b.status,b.payment_status,b.service_amount_cents,b.expires_at,
 (select x.snapshot from luence_membership_private.color9_booking_refs x where x.booking_id=b.id) as color_reference,
 (select c.plan_name from luence_membership_private.booking_links l join luence_membership_private.contracts c on c.id=l.contract_id where l.booking_id=b.id) as plan_name,
 case when b.payment_status='paid' then b.service_amount_cents else coalesce((select sum(p.amount_cents) from luence_admin_private.receipt_batches x join luence_admin_private.receipt_parts p on p.batch_id=x.id where x.booking_id=b.id),0) end as paid_cents
 from public.luence_bookings b where b.booking_date between p_start and p_end
 ) q),'[]'::jsonb);
end; $function$;
