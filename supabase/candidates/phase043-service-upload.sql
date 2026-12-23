begin;
alter table public.ls_media drop constraint ls_media_kind_check;
alter table public.ls_media add constraint ls_media_kind_check check(kind in('portfolio','inspiration','service'));
create table ls_private.service_assets(
 media_id uuid primary key references public.ls_media(id),
 service_id text not null references public.ls_services(id),
 alt text not null check(char_length(trim(alt)) between 2 and 200),
 image_url text not null,
 actor uuid not null references auth.users(id),
 created_at timestamptz not null default now(),
 removed_at timestamptz
);
create unique index service_asset_current on ls_private.service_assets(service_id) where removed_at is null;
alter table ls_private.service_assets enable row level security;
revoke all on ls_private.service_assets from public,anon,authenticated;

-- Only the existing validated media edge function calls this endpoint after AAL2 check.
create function public.ls_service_media_register(p_actor uuid,p_id uuid,p_original_mime text,p_original_size bigint,p_meta jsonb,p_public_url text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare s text; alt text;
begin
 if auth.jwt()->>'role' is distinct from 'service_role' then raise exception 'Service only' using errcode='42501';end if;
 if not exists(select 1 from public.luence_admin_users a join auth.users u on u.id=a.user_id where a.user_id=p_actor and u.email_confirmed_at is not null) then raise exception 'Admin required' using errcode='42501';end if;
 perform ls_private.require_feature('admin');perform ls_private.require_feature('media');perform ls_private.lock_studio();
 s:=p_meta->>'service_id';alt:=trim(coalesce(p_meta->>'alt',''));
 if p_meta->>'consent' is distinct from 'true' or char_length(alt) not between 2 and 200 or p_public_url is null or right(p_public_url,char_length(p_id::text)+7)<>'?asset='||p_id::text then raise exception 'Invalid service media fields';end if;
 if not exists(select 1 from public.ls_services where id=s and archived_at is null) then raise exception 'Service unavailable';end if;
 insert into public.ls_media(id,owner_user_id,kind,original_path,image_path,thumb_path,original_mime,original_size,consent_at)
 values(p_id,p_actor,'service',p_id::text||'/original.'||case when p_original_mime='image/png' then 'png' else 'jpg' end,p_id::text||'/image.jpg',p_id::text||'/thumb.jpg',p_original_mime,p_original_size,now());
 update ls_private.service_assets set removed_at=now() where service_id=s and removed_at is null;
 insert into ls_private.service_assets(media_id,service_id,alt,image_url,actor) values(p_id,s,alt,p_public_url,p_actor);
 -- Selecting a dedicated asset replaces the portfolio assignment, without deleting the look.
 delete from ls_private.service_media where service_id=s;
 insert into public.ls_audit(actor,action,target) values(p_actor,'service_asset_publish',p_id);
 return jsonb_build_object('ok',true,'id',p_id,'media_id',p_id);
end $$;
create function public.ls_admin_service_asset_remove(p_service text) returns jsonb
language plpgsql security definer set search_path='' as $$
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('media');perform ls_private.lock_studio();
 update ls_private.service_assets set removed_at=now() where service_id=p_service and removed_at is null;
 insert into public.ls_audit(actor,action) values(auth.uid(),'service_asset_remove');
 return jsonb_build_object('ok',true);
end $$;
create or replace function public.ls_admin_service_media() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform ls_private.require_admin();perform ls_private.require_feature('media');
 return jsonb_build_object('assignments',(select coalesce(jsonb_agg(to_jsonb(m)),'[]') from ls_private.service_media m),
 'portfolio',(select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'title',p.title,'alt',p.alt,'image_url',p.image_url) order by p.title),'[]') from public.ls_portfolio p where p.status='published'),
 'direct',(select coalesce(jsonb_agg(jsonb_build_object('service_id',a.service_id,'media_id',a.media_id,'alt',a.alt,'image_url',a.image_url)),'[]') from ls_private.service_assets a where a.removed_at is null));
end $$;
create or replace function public.ls_admin_service_media_save(p_service text,p_look uuid,p_alt text default null) returns jsonb language plpgsql security definer set search_path='' as $$
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('media');perform ls_private.lock_studio();
 if not exists(select 1 from public.ls_services where id=p_service and archived_at is null) then raise exception 'Service unavailable';end if;
 if p_look is null then delete from ls_private.service_media where service_id=p_service;
 else
 if not exists(select 1 from public.ls_portfolio where id=p_look and status='published') then raise exception 'Published image required';end if;
 insert into ls_private.service_media(service_id,look_id,alt) values(p_service,p_look,trim(p_alt))
 on conflict(service_id) do update set look_id=excluded.look_id,alt=excluded.alt,changed_at=now();
 end if;
 update ls_private.service_assets set removed_at=now() where service_id=p_service and removed_at is null;
 insert into public.ls_audit(actor,action) values(auth.uid(),'service_media_save');
 return jsonb_build_object('ok',true);
end $$;
create or replace function public.ls_catalog() returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(to_jsonb(s)-'archived_at'||case when a.media_id is not null then jsonb_build_object('image_url',a.image_url,'image_alt',a.alt) when p.id is not null then jsonb_build_object('image_url',p.image_url,'image_alt',m.alt) else '{}'::jsonb end order by s.sort_order,s.id),'[]')
 from public.ls_services s left join ls_private.service_assets a on a.service_id=s.id and a.removed_at is null left join ls_private.service_media m on m.service_id=s.id left join public.ls_portfolio p on p.id=m.look_id and p.status='published' where s.active and s.archived_at is null
$$;
create or replace function public.ls_media_lookup(p_id uuid,p_actor uuid,p_admin boolean,p_thumb boolean) returns text
language sql stable security definer set search_path='' as $$
 select case when p_thumb then m.thumb_path else m.image_path end from public.ls_media m where m.id=p_id and (
 (m.kind='portfolio' and exists(select 1 from public.ls_portfolio p where p.media_id=m.id and p.status='published'))
 or (m.kind='service' and exists(select 1 from ls_private.service_assets a join public.ls_services s on s.id=a.service_id where a.media_id=m.id and a.removed_at is null and s.active and s.archived_at is null))
 or (p_admin and exists(select 1 from public.luence_admin_users a where a.user_id=p_actor))
 or (m.kind='inspiration' and m.owner_user_id=p_actor and exists(select 1 from public.ls_inspiration i where i.media_id=m.id and i.removed_at is null)))
$$;
revoke all on function public.ls_service_media_register(uuid,uuid,text,bigint,jsonb,text),public.ls_media_lookup(uuid,uuid,boolean,boolean),public.ls_admin_service_asset_remove(text) from public,anon,authenticated;
grant execute on function public.ls_service_media_register(uuid,uuid,text,bigint,jsonb,text),public.ls_media_lookup(uuid,uuid,boolean,boolean) to service_role;
grant execute on function public.ls_admin_service_asset_remove(text) to authenticated;
notify pgrst,'reload schema';
commit;
