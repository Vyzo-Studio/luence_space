begin;
-- A verified account may claim an offline record only with a short-lived, single-use
-- invitation issued after in-person identity verification by an AAL2 administrator.
-- No automatic phone/email matching, no reassignment of existing histories.
create table ls_private.offline_link (
 id uuid primary key default gen_random_uuid(),
 customer_id uuid not null references public.ls_customers(id),
 target_user uuid not null references auth.users(id),
 target_email text not null,
 digest bytea not null unique,
 issued_by uuid not null references auth.users(id),
 issued_at timestamptz not null default now(),
 expires_at timestamptz not null default now()+interval '15 minutes',
 used_at timestamptz, revoked_at timestamptz
);
alter table ls_private.offline_link enable row level security;
revoke all on ls_private.offline_link from public,anon,authenticated;
create unique index offline_link_customer_active on ls_private.offline_link(customer_id) where used_at is null and revoked_at is null;
create unique index offline_link_user_active on ls_private.offline_link(target_user) where used_at is null and revoked_at is null;
create function public.ls_admin_offline_link(p_customer uuid,p_action text,p_email text default null,p_verified boolean default false) returns jsonb
language plpgsql security definer set search_path='' as $$
declare target uuid; code text; mail text; c public.ls_customers%rowtype;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('account');perform ls_private.lock_studio();
 select * into c from public.ls_customers where id=p_customer and user_id is null for update;
 if c.id is null then raise exception 'Offline contact required' using errcode='42501';end if;
 if p_action='revoke' then
  update ls_private.offline_link set revoked_at=now() where customer_id=c.id and used_at is null and revoked_at is null;
  insert into public.ls_audit(actor,action,target) values(auth.uid(),'offline_link_revoke',c.id);
  return jsonb_build_object('ok',true);
 end if;
 if p_action<>'issue' or p_verified is distinct from true then raise exception 'Documented in-person identity verification required' using errcode='42501';end if;
 mail:=lower(trim(coalesce(p_email,'')));
 select id into target from auth.users where lower(email)=mail and email_confirmed_at is not null;
 if target is null or exists(select 1 from public.luence_admin_users where user_id=target)
 or exists(select 1 from public.ls_customers where user_id=target) then raise exception 'Account requires manual reconciliation' using errcode='42501';end if;
 -- The code is returned once, never stored as plaintext. Contact details do not serve as proof.
 update ls_private.offline_link set revoked_at=now() where (customer_id=c.id or target_user=target) and used_at is null and revoked_at is null;
 code:=encode(extensions.gen_random_bytes(16),'hex');
 insert into ls_private.offline_link(customer_id,target_user,target_email,digest,issued_by) values(c.id,target,mail,extensions.digest(code,'sha256'),auth.uid());
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'offline_link_issue',c.id);
 return jsonb_build_object('ok',true,'code',code,'expires_minutes',15);
end $$;
create function public.ls_offline_link_status() returns jsonb
language plpgsql security definer set search_path='' as $$
declare p text; mail text;
begin
 perform ls_private.require_feature('account');
 select raw_user_meta_data->>'phone',lower(email) into p,mail from auth.users where id=auth.uid() and email_confirmed_at is not null;
 if mail is null then raise exception 'Verified account required' using errcode='42501';end if;
 if exists(select 1 from public.ls_customers where user_id=auth.uid()) then return jsonb_build_object('required',false);end if;
 return jsonb_build_object('required',exists(select 1 from public.ls_customers where phone=p and user_id is null) or exists(select 1 from ls_private.offline_link where target_user=auth.uid() and used_at is null and revoked_at is null and expires_at>now() and target_email=mail));
end $$;
create function public.ls_offline_link_claim(p_code text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare invitation ls_private.offline_link%rowtype; mail text;
begin
 perform ls_private.require_feature('account');perform ls_private.require_account_acceptance(auth.uid());perform ls_private.lock_studio();
 select lower(email) into mail from auth.users where id=auth.uid() and email_confirmed_at is not null;
 if mail is null or p_code is null or p_code !~ '^[0-9a-f]{32}$' or exists(select 1 from public.ls_customers where user_id=auth.uid()) then raise exception 'Link unavailable' using errcode='42501';end if;
 select * into invitation from ls_private.offline_link where digest=extensions.digest(p_code,'sha256') and target_user=auth.uid() and target_email=mail and used_at is null and revoked_at is null and expires_at>now() for update;
 if invitation.id is null then raise exception 'Link unavailable' using errcode='42501';end if;
 update public.ls_customers set user_id=auth.uid() where id=invitation.customer_id and user_id is null;
 if not found then raise exception 'Link unavailable' using errcode='42501';end if;
 update ls_private.offline_link set used_at=now() where id=invitation.id;
 insert into public.ls_audit(actor,action,target) values(auth.uid(),'offline_link_claim',invitation.customer_id);
 return jsonb_build_object('ok',true);
end $$;
-- Protect against accidental duplicate profile creation before the claim. No automatic
-- merge (including profiles with history); identity mismatches require reconciliation.
create or replace function ls_private.customer() returns uuid language plpgsql security definer set search_path='' as $$
declare c uuid; n text; p text;
begin
 perform ls_private.require_feature('account');
 if auth.uid() is null or not exists(select 1 from auth.users where id=auth.uid() and email_confirmed_at is not null) then raise exception 'Verified account required' using errcode='42501';end if;
 perform ls_private.require_account_acceptance(auth.uid());
 select id into c from public.ls_customers where user_id=auth.uid();
 if c is not null then return c;end if;
 perform ls_private.lock_studio();
 select id into c from public.ls_customers where user_id=auth.uid();
 if c is not null then return c;end if;
 if (public.ls_offline_link_status()->>'required')::boolean then raise exception 'Offline link required' using errcode='42501';end if;
 select raw_user_meta_data->>'full_name',raw_user_meta_data->>'phone' into n,p from auth.users where id=auth.uid();
 if n is null or p is null then raise exception 'Profile requires secure reconciliation';end if;
 insert into public.ls_customers(user_id,full_name,phone) values(auth.uid(),n,p) on conflict(user_id) do nothing;
 select id into c from public.ls_customers where user_id=auth.uid();return c;
end $$;
revoke all on function public.ls_admin_offline_link(uuid,text,text,boolean),public.ls_offline_link_status(),public.ls_offline_link_claim(text) from public,anon,authenticated;
grant execute on function public.ls_admin_offline_link(uuid,text,text,boolean),public.ls_offline_link_status(),public.ls_offline_link_claim(text) to authenticated;
notify pgrst,'reload schema';
commit;
