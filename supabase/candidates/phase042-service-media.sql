begin;
-- Service media references only explicitly published portfolio assets; existing upload
-- validation and private bucket remain authoritative. No arbitrary URL or private photo.
create table ls_private.service_media(
 service_id text primary key references public.ls_services(id),
 look_id uuid not null references public.ls_portfolio(id),
 alt text not null check(char_length(trim(alt)) between 2 and 200),
 changed_at timestamptz not null default now()
);
alter table ls_private.service_media enable row level security;
revoke all on ls_private.service_media from public,anon,authenticated;
create function public.ls_admin_service_media() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform ls_private.require_admin();perform ls_private.require_feature('media');
 return jsonb_build_object('assignments',(select coalesce(jsonb_agg(to_jsonb(m)),'[]') from ls_private.service_media m),
 'portfolio',(select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'title',p.title,'alt',p.alt,'image_url',p.image_url) order by p.title),'[]') from public.ls_portfolio p where p.status='published'));
end $$;
create function public.ls_admin_service_media_save(p_service text,p_look uuid,p_alt text default null) returns jsonb language plpgsql security definer set search_path='' as $$
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('media');perform ls_private.lock_studio();
 if not exists(select 1 from public.ls_services where id=p_service and archived_at is null) then raise exception 'Service unavailable';end if;
 if p_look is null then delete from ls_private.service_media where service_id=p_service;
 else
 if not exists(select 1 from public.ls_portfolio where id=p_look and status='published') then raise exception 'Published image required';end if;
 insert into ls_private.service_media(service_id,look_id,alt) values(p_service,p_look,trim(p_alt))
 on conflict(service_id) do update set look_id=excluded.look_id,alt=excluded.alt,changed_at=now();
 end if;
 insert into public.ls_audit(actor,action) values(auth.uid(),'service_media_save');
 return jsonb_build_object('ok',true);
end $$;
create or replace function public.ls_catalog() returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(to_jsonb(s)-'archived_at'||case when p.id is not null then jsonb_build_object('image_url',p.image_url,'image_alt',m.alt) else '{}'::jsonb end order by s.sort_order,s.id),'[]')
 from public.ls_services s left join ls_private.service_media m on m.service_id=s.id left join public.ls_portfolio p on p.id=m.look_id and p.status='published' where s.active and s.archived_at is null
$$;
revoke all on function public.ls_admin_service_media(),public.ls_admin_service_media_save(text,uuid,text) from public,anon,authenticated;
grant execute on function public.ls_admin_service_media(),public.ls_admin_service_media_save(text,uuid,text) to authenticated;
notify pgrst,'reload schema';
commit;
