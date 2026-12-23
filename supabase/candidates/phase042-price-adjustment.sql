begin;
-- An explicit discount before completion is not a receipt, refund or credit movement.
create table ls_private.booking_price_adjustments(
 id uuid primary key default gen_random_uuid(),booking_id uuid not null references public.ls_bookings(id),
 request_id uuid not null unique,actor uuid not null references auth.users(id),
 previous_cents integer not null check(previous_cents>0),new_cents integer not null check(new_cents>0),
 reason text not null check(char_length(trim(reason)) between 3 and 500),created_at timestamptz not null default now()
);
alter table ls_private.booking_price_adjustments enable row level security;
revoke all on ls_private.booking_price_adjustments from public,anon,authenticated;
create index ls_booking_price_adjustment_booking_idx on ls_private.booking_price_adjustments(booking_id,created_at);
create function public.ls_admin_adjust_price(p_booking uuid,p_expected integer,p_price integer,p_reason text,p_request uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare b public.ls_bookings%rowtype; a ls_private.booking_price_adjustments%rowtype; aid uuid;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('commercial');perform ls_private.lock_studio();
 if p_request is null or p_price is null or p_expected is null or p_reason is null then raise exception 'Missing adjustment fields';end if;
 select * into a from ls_private.booking_price_adjustments where request_id=p_request;
 if found then
 if a.booking_id=p_booking and a.previous_cents=p_expected and a.new_cents=p_price and a.reason=trim(p_reason) then return jsonb_build_object('ok',true,'id',a.id);end if;
 raise exception 'Adjustment request conflict' using errcode='23505';
 end if;
 select * into b from public.ls_bookings where id=p_booking and status in('pending','confirmed') and plan_line_id is null for update;
 if not found then raise exception 'Only unpaid active individual appointments may be adjusted';end if;
 if coalesce(b.negotiated_cents,b.price_cents)<>p_expected then raise exception 'Price changed; reload appointment' using errcode='23505';end if;
 if p_price not between 1 and b.price_cents or p_price=p_expected or exists(select 1 from public.ls_receipts where booking_id=b.id) then raise exception 'Invalid adjustment or payment already recorded';end if;
 insert into ls_private.booking_price_adjustments(booking_id,request_id,actor,previous_cents,new_cents,reason) values(b.id,p_request,auth.uid(),p_expected,p_price,trim(p_reason)) returning id into aid;
 update public.ls_bookings set negotiated_cents=p_price where id=b.id;
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'booking_price_adjustment',b.id);
 return jsonb_build_object('ok',true,'id',aid);
end $$;
create function public.ls_admin_price_history(p_booking uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('commercial');
 return (select coalesce(jsonb_agg(to_jsonb(a)-'request_id'-'actor' order by created_at desc),'[]') from ls_private.booking_price_adjustments a where a.booking_id=p_booking);
end $$;
revoke all on function public.ls_admin_adjust_price(uuid,integer,integer,text,uuid),public.ls_admin_price_history(uuid) from public,anon,authenticated;
grant execute on function public.ls_admin_adjust_price(uuid,integer,integer,text,uuid),public.ls_admin_price_history(uuid) to authenticated;
notify pgrst,'reload schema';
commit;
