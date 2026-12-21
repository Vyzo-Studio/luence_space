-- Compatible payment-method extension. Historical "card" rows remain unclassified.
begin;
alter table public.ls_receipts drop constraint ls_receipts_method_check;
alter table public.ls_receipts add constraint ls_receipts_method_check check(method in('cash','pix','card','credit_card','debit_card'));
alter table public.ls_expenses drop constraint ls_expenses_method_check;
alter table public.ls_expenses add constraint ls_expenses_method_check check(method in('cash','pix','card','credit_card','debit_card'));
alter table public.ls_refunds drop constraint ls_refunds_method_check;
alter table public.ls_refunds add constraint ls_refunds_method_check check(method in('cash','pix','card','credit_card','debit_card'));
create index ls_receipts_created_idx on public.ls_receipts(created_at);
create index ls_expenses_created_idx on public.ls_expenses(created_at);
create index ls_refunds_created_idx on public.ls_refunds(created_at);
-- Reuse the earlier audited receipt/refund/expense routines inside the same transaction.
-- New card types are classified on newly inserted rows only; a historical generic card
-- with a repeated request ID is never silently reclassified.
create function public.ls_admin_payment(p_action text,p_payload jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare x jsonb:=coalesce(p_payload,'{}'); k text:=x->>'method'; rid uuid:=(x->>'request_id')::uuid;
 r public.ls_receipts%rowtype; e public.ls_expenses%rowtype; f public.ls_refunds%rowtype; result jsonb; translated text;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('commercial');perform ls_private.lock_studio();
 if p_action not in('booking_receipt','plan_receipt','expense','refund_plan') or rid is null or k is null or k not in('cash','pix','credit_card','debit_card') then raise exception 'Invalid payment fields';end if;
 if p_action in('booking_receipt','plan_receipt') then
  select * into r from public.ls_receipts where request_id=rid;
  if found then
   if r.method=k and r.amount_cents=(x->>'amount_cents')::bigint and
    ((p_action='booking_receipt' and r.booking_id=(x->>'booking_id')::uuid and r.plan_id is null and exists(select 1 from public.ls_bookings b where b.id=r.booking_id and b.negotiated_cents=(x->>'agreed_cents')::integer))
    or (p_action='plan_receipt' and r.plan_id=(x->>'plan_id')::uuid and r.booking_id is null))
    then return jsonb_build_object('ok',true,'id',r.id);end if;
   raise exception 'Payment request conflict' using errcode='23505';
  end if;
 elsif p_action='expense' then
  select * into e from public.ls_expenses where request_id=rid;
  if found then
   if e.method=k and e.amount_cents=(x->>'amount_cents')::bigint and e.description=x->>'description' then return jsonb_build_object('ok',true,'id',e.id);end if;
   raise exception 'Payment request conflict' using errcode='23505';
  end if;
 else
  select * into f from public.ls_refunds where request_id=rid;
  if found then
   if f.method=k and f.plan_id=(x->>'plan_id')::uuid and f.reason=x->>'reason' then return jsonb_build_object('ok',true,'id',f.id);end if;
   raise exception 'Payment request conflict' using errcode='23505';
  end if;
 end if;
 translated:=case when k in('credit_card','debit_card') then 'card' else k end;
 result:=public.ls_admin_action(p_action,x||jsonb_build_object('method',translated));
 if k<>translated then
  if p_action in('booking_receipt','plan_receipt') then update public.ls_receipts set method=k where request_id=rid;
  elsif p_action='expense' then update public.ls_expenses set method=k where request_id=rid;
  else update public.ls_refunds set method=k where request_id=rid;end if;
  if not found then raise exception 'Missing newly inserted payment';end if;
 end if;
 return result;
end $$;

create function public.ls_admin_financial_summary(p_from date,p_to date) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare old jsonb; a timestamptz;z timestamptz; received bigint; refunds bigint; expenses bigint; services jsonb;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('commercial');
 old:=public.ls_reports(p_from,p_to);
 a:=p_from::timestamp at time zone 'America/Sao_Paulo';z:=(p_to+1)::timestamp at time zone 'America/Sao_Paulo';
 received:=(old->>'receipts')::bigint;refunds:=(old->>'refunds')::bigint;expenses:=(old->>'expenses')::bigint;
 -- Actual receipts by service are attributed to avulsos only. Plan receipts stay separate:
 -- allocation among service credits is not an approved accounting rule.
 select coalesce(jsonb_agg(to_jsonb(v) order by v.service_name),'[]') into services from (
  select b.service_id,b.service_name,sum(r.amount_cents)::bigint received_cents,count(*) receipt_count
  from public.ls_receipts r join public.ls_bookings b on b.id=r.booking_id
  where r.created_at>=a and r.created_at<z group by b.service_id,b.service_name
 ) v;
 return old||jsonb_build_object('net_cents',received-refunds-expenses,
 'expected_cents',(select coalesce(sum(coalesce(b.negotiated_cents,b.price_cents)),0) from public.ls_bookings b where b.day between p_from and p_to and b.status in('pending','confirmed','completed') and b.plan_line_id is null),
 'outstanding_cents',(select coalesce(sum(greatest(coalesce(b.negotiated_cents,b.price_cents)-(select coalesce(sum(r.amount_cents),0) from public.ls_receipts r where r.booking_id=b.id),0)),0) from public.ls_bookings b where b.day between p_from and p_to and b.status in('confirmed','completed') and b.plan_line_id is null),
 'service_receipts',services,
 'plan_receipts',(select coalesce(sum(amount_cents),0) from public.ls_receipts where plan_id is not null and created_at>=a and created_at<z),
 'no_show_count',(select count(*) from public.ls_bookings where status='no_show' and day between p_from and p_to));
end $$;
revoke all on function public.ls_admin_payment(text,jsonb),public.ls_admin_financial_summary(date,date) from public,anon,authenticated;
grant execute on function public.ls_admin_payment(text,jsonb),public.ls_admin_financial_summary(date,date) to authenticated;
notify pgrst,'reload schema';
commit;
