begin;
-- A refund is a historical record of money already returned outside this system.
-- It is never calculated as an automatic penalty, transfer or charge.
alter table public.ls_refunds alter column plan_id drop not null;
alter table public.ls_refunds add column booking_id uuid references public.ls_bookings(id);
alter table public.ls_refunds add constraint ls_refunds_exact_target check((plan_id is null)<>(booking_id is null));
create index ls_refunds_booking_idx on public.ls_refunds(booking_id) where booking_id is not null;
create function public.ls_admin_booking_refund(p_booking uuid,p_amount bigint,p_method text,p_reason text,p_request uuid,p_confirmed boolean) returns jsonb
language plpgsql security definer set search_path='' as $$
declare b public.ls_bookings%rowtype; f public.ls_refunds%rowtype; cash uuid; received bigint; refunded bigint; fid uuid;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('commercial');perform ls_private.lock_studio();
 if p_confirmed is distinct from true or p_request is null or p_amount is null or p_amount<=0 or p_method is null or p_method not in('cash','pix','credit_card','debit_card') or char_length(trim(coalesce(p_reason,''))) not between 3 and 500 then raise exception 'Invalid refund fields';end if;
 select * into f from public.ls_refunds where request_id=p_request;
 if found then
 if f.booking_id=p_booking and f.amount_cents=p_amount and f.method=p_method and f.reason=trim(p_reason) then return jsonb_build_object('ok',true,'id',f.id);end if;
 raise exception 'Refund request conflict' using errcode='23505';end if;
 select * into b from public.ls_bookings where id=p_booking and plan_line_id is null and status in('cancelled','no_show','completed') for update;
 if not found then raise exception 'Finalized individual appointment required';end if;
 select coalesce(sum(amount_cents),0) into received from public.ls_receipts where booking_id=b.id;
 select coalesce(sum(amount_cents),0) into refunded from public.ls_refunds where booking_id=b.id;
 if p_amount>received-refunded then raise exception 'Refund exceeds received balance';end if;
 select id into cash from public.ls_cash where status='open' for update;
 if p_method='cash' and cash is null then raise exception 'Open cash first';end if;
 insert into public.ls_refunds(booking_id,amount_cents,method,cash_id,reason,request_id) values(b.id,p_amount,p_method,cash,trim(p_reason),p_request) returning id into fid;
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'booking_refund_record',b.id);
 return jsonb_build_object('ok',true,'id',fid);
end $$;
create function public.ls_admin_booking_refunds(p_booking uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('commercial');
 return (select coalesce(jsonb_agg(to_jsonb(f)-'request_id' order by created_at desc),'[]') from public.ls_refunds f where booking_id=p_booking);
end $$;
create function public.ls_customer_booking_refunds() returns jsonb language plpgsql security definer set search_path='' as $$
declare c uuid;
begin
 c:=ls_private.customer();
 return (select coalesce(jsonb_agg(jsonb_build_object('amount_cents',r.amount_cents,'method',r.method,'created_at',r.created_at,'booking_id',r.booking_id) order by r.created_at desc),'[]') from public.ls_refunds r join public.ls_bookings b on b.id=r.booking_id where b.customer_id=c);
end $$;
-- Discount may be revised after a partial payment, but never below the actual
-- received amount and never as an automatic refund. Keep price-history audit.
create or replace function public.ls_admin_adjust_price(p_booking uuid,p_expected integer,p_price integer,p_reason text,p_request uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare b public.ls_bookings%rowtype; a ls_private.booking_price_adjustments%rowtype; aid uuid; received bigint;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('commercial');perform ls_private.lock_studio();
 if p_request is null or p_price is null or p_expected is null or p_reason is null then raise exception 'Missing adjustment fields';end if;
 select * into a from ls_private.booking_price_adjustments where request_id=p_request;
 if found then
 if a.booking_id=p_booking and a.previous_cents=p_expected and a.new_cents=p_price and a.reason=trim(p_reason) then return jsonb_build_object('ok',true,'id',a.id);end if;
 raise exception 'Adjustment request conflict' using errcode='23505';end if;
 select * into b from public.ls_bookings where id=p_booking and status in('pending','confirmed') and plan_line_id is null for update;
 if not found then raise exception 'Active individual appointment required';end if;
 if coalesce(b.negotiated_cents,b.price_cents)<>p_expected then raise exception 'Price changed; reload appointment' using errcode='23505';end if;
 select coalesce(sum(amount_cents),0) into received from public.ls_receipts where booking_id=b.id;
 if p_price not between greatest(1,received) and b.price_cents or p_price=p_expected or exists(select 1 from public.ls_refunds where booking_id=b.id) then raise exception 'Invalid adjustment or exceeds received balance';end if;
 insert into ls_private.booking_price_adjustments(booking_id,request_id,actor,previous_cents,new_cents,reason) values(b.id,p_request,auth.uid(),p_expected,p_price,trim(p_reason)) returning id into aid;
 update public.ls_bookings set negotiated_cents=p_price where id=b.id;
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'booking_price_adjustment',b.id);
 return jsonb_build_object('ok',true,'id',aid);
end $$;
revoke all on function public.ls_admin_booking_refund(uuid,bigint,text,text,uuid,boolean),public.ls_admin_booking_refunds(uuid),public.ls_customer_booking_refunds() from public,anon,authenticated;
grant execute on function public.ls_admin_booking_refund(uuid,bigint,text,text,uuid,boolean),public.ls_admin_booking_refunds(uuid),public.ls_customer_booking_refunds() to authenticated;
notify pgrst,'reload schema';
commit;
