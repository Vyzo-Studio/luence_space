-- Synthetic PostgreSQL fixture, never a production migration.
-- Minimal role and schema contract; this is not the full Supabase stack.
CREATE ROLE anon NOLOGIN;
CREATE ROLE authenticated NOLOGIN;
CREATE SCHEMA auth;
CREATE TABLE auth.users(id uuid PRIMARY KEY,email text,email_confirmed_at timestamptz);
CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid
$$;
GRANT USAGE ON SCHEMA auth TO anon,authenticated;
GRANT EXECUTE ON FUNCTION auth.uid() TO anon,authenticated;
CREATE TABLE public.luence_admin_users(user_id uuid PRIMARY KEY REFERENCES auth.users(id));
ALTER TABLE public.luence_admin_users ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.luence_admin_users FROM PUBLIC,anon,authenticated;
-- Definition matches the reviewed production admin membership predicate.
CREATE FUNCTION public.luence_is_admin() RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
 SELECT EXISTS (SELECT 1 FROM public.luence_admin_users a WHERE a.user_id=auth.uid())
$$;
REVOKE ALL ON FUNCTION public.luence_is_admin() FROM PUBLIC,anon,authenticated;
CREATE SCHEMA luence_membership_private;
REVOKE ALL ON SCHEMA luence_membership_private FROM PUBLIC,anon,authenticated;
CREATE FUNCTION luence_membership_private.require_admin() RETURNS void LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
BEGIN
 IF auth.uid() IS NULL OR NOT coalesce(public.luence_is_admin(),false) THEN
 RAISE EXCEPTION 'Administrative access required' USING ERRCODE='42501';
 END IF;
END $$;
-- Approved V12 anchor; no production rows.
CREATE FUNCTION public.luence_is_open_day(p_day date) RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path='' AS $$
 SELECT (p_day-date '2026-10-03')%2=0
$$;
CREATE TABLE public.luence_blocked_slots(booking_date date NOT NULL,booking_time time NOT NULL);
CREATE TABLE public.luence_bookings(booking_date date NOT NULL,booking_time time NOT NULL,duration_minutes integer NOT NULL,status text NOT NULL,expires_at timestamptz);
CREATE TABLE public.luence_services(id text PRIMARY KEY,name text NOT NULL,price_cents integer NOT NULL,duration_minutes integer NOT NULL,active boolean NOT NULL DEFAULT true);
