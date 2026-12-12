begin;
create table public.ls_business_settings(
 id boolean primary key default true check(id),
 controller text not null default '' check(char_length(controller)<=160),
 legal_email text not null default '' check(char_length(legal_email)<=254),
 whatsapp text not null default '' check(whatsapp='' or whatsapp ~ '^\+55[0-9]{10,11}$'),
 instagram text not null default '' check(instagram='' or instagram ~ '^[A-Za-z0-9._]{1,30}$'),
 retention text not null default '' check(char_length(retention)<=2000),
 confirmed boolean not null default false,
 updated_at timestamptz not null default now()
);
insert into public.ls_business_settings(id) values(true);
alter table public.ls_business_settings enable row level security;
revoke all on public.ls_business_settings from public,anon,authenticated;
create function public.ls_admin_setup(p_payload jsonb default null) returns jsonb
language plpgsql security definer set search_path='' as $$
declare x jsonb:=p_payload; c text; e text; w text; i text; r text;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');
 if x is not null then
  c:=trim(coalesce(x->>'controller',''));e:=trim(coalesce(x->>'legal_email',''));w:=trim(coalesce(x->>'whatsapp',''));i:=trim(coalesce(x->>'instagram',''));r:=trim(coalesce(x->>'retention',''));
  if x->>'confirmed' is distinct from 'true' or char_length(c)<3 or e !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' or char_length(r)<10 then raise exception 'Confirme controlador, e-mail e política de retenção';end if;
  update public.ls_business_settings set controller=c,legal_email=e,whatsapp=w,instagram=i,retention=r,confirmed=true,updated_at=now() where id;
  insert into public.ls_audit(actor,action) values(auth.uid(),'business_settings_confirmed');
 end if;
 return jsonb_build_object('business',(select to_jsonb(b) from public.ls_business_settings b where id),'schedule',(select to_jsonb(s) from public.ls_schedule s where id),'durations',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'name',name,'duration_minutes',duration_minutes) order by sort_order),'[]') from public.ls_services where active),'timezone','America/Sao_Paulo');
end$$;
create function public.ls_public_business() returns jsonb
language sql stable security definer set search_path='' as $$
 select case when confirmed then jsonb_build_object('controller',controller,'legal_email',legal_email,'whatsapp',whatsapp,'instagram',instagram,'retention',retention) else '{}'::jsonb end from public.ls_business_settings where id
$$;
revoke all on function public.ls_admin_setup(jsonb),public.ls_public_business() from public,anon,authenticated;
grant execute on function public.ls_admin_setup(jsonb) to authenticated;
grant execute on function public.ls_public_business() to anon,authenticated;
notify pgrst,'reload schema';
commit;
