-- V13 candidate only: apply in isolated staging before deploying the paired image edge function.
-- Use after review of V11/V12 gates. Never execute this file against production as a test.
begin;
create function public.luence_portfolio_upload_allowed()
returns boolean language sql stable security definer set search_path='' as $$
  select auth.uid() is not null and coalesce(public.luence_is_admin(),false);
$$;
revoke all on function public.luence_portfolio_upload_allowed() from public, anon, authenticated;
grant execute on function public.luence_portfolio_upload_allowed() to authenticated;
commit;
