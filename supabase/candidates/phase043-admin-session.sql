begin;
-- Recovery + MFA may enable password replacement at Auth, but cannot serve as
-- a standard administrative session. Only provider-signed AMR claims are used.
create function ls_private.admin_password_session() returns boolean language sql stable set search_path='' as $$
 select coalesce(auth.jwt()->'amr' @> '[{"method":"password"}]'::jsonb,false)
 and not coalesce(auth.jwt()->'amr' @> '[{"method":"recovery"}]'::jsonb,false)
$$;
revoke all on function ls_private.admin_password_session() from public,anon,authenticated;
create or replace function ls_private.is_admin() returns boolean language sql stable security definer set search_path='' as $$
 select auth.uid() is not null and (auth.jwt()->>'aal')='aal2' and ls_private.admin_password_session()
 and exists(select 1 from public.luence_admin_users where user_id=auth.uid())
$$;
create or replace function public.ls_admin_access() returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('allowed',coalesce(ls_private.is_admin(),false) and coalesce((select admin_enabled from public.ls_release_flags where id),false),
 'mfa_required',auth.uid() is not null and ls_private.admin_password_session() and exists(select 1 from public.luence_admin_users where user_id=auth.uid()) and coalesce(auth.jwt()->>'aal','')<>'aal2')
$$;
notify pgrst,'reload schema';
commit;
