begin;
alter table public.ls_site add column professional text not null default '';
alter table public.ls_site add column promotion text not null default '';
create table ls_private.site_draft(
 id boolean primary key default true check(id), payload jsonb not null, base jsonb not null,
 revision uuid not null default gen_random_uuid(), actor uuid not null references auth.users(id), updated_at timestamptz not null default now()
);
alter table ls_private.site_draft enable row level security;
revoke all on ls_private.site_draft from public,anon,authenticated;
create function public.ls_admin_cms(p_action text,p_payload jsonb default '{}') returns jsonb language plpgsql security definer set search_path='' as $$
declare current_site jsonb; saved ls_private.site_draft%rowtype; revision_id bigint; p jsonb; new_revision uuid;
begin
 perform ls_private.require_admin();perform ls_private.require_feature('admin');perform ls_private.require_feature('media');perform ls_private.lock_studio();
 select to_jsonb(s)-'id' into current_site from public.ls_site s where id for update;
 select * into saved from ls_private.site_draft where id;
 if p_action='read' then return jsonb_build_object('published',current_site,'draft',saved.payload,'revision',saved.revision,
 'history',(select coalesce(jsonb_agg(jsonb_build_object('id',r.id,'created_at',r.created_at) order by r.id desc),'[]') from (select id,created_at from public.ls_site_revisions order by id desc limit 50) r));end if;
 if p_action in('save','restore_draft') then
 if saved.revision is distinct from nullif(p_payload->>'expected_revision','')::uuid then raise exception 'Draft changed; reload' using errcode='23505';end if;
 if p_action='restore_draft' then
 select payload into p from public.ls_site_revisions where id=(p_payload->>'history_id')::bigint;
 if p is null then raise exception 'Revision unavailable';end if;
 else p:=p_payload->'content';end if;
 if jsonb_typeof(p) is distinct from 'object' then raise exception 'Invalid content';end if;
 p:=jsonb_build_object('about',coalesce(p->>'about',''),'faq',coalesce(p->>'faq',''),'contact',coalesce(p->>'contact',''),'professional',coalesce(p->>'professional',''),'promotion',coalesce(p->>'promotion',''));
 if exists(select 1 from jsonb_each_text(p) e where char_length(e.value)>case when e.key='faq' then 8000 else 2000 end) then raise exception 'Content too long';end if;
 insert into ls_private.site_draft(id,payload,base,actor) values(true,p,current_site,auth.uid())
 on conflict(id) do update set payload=excluded.payload,base=excluded.base,actor=excluded.actor,revision=gen_random_uuid(),updated_at=now() returning revision into new_revision;
 return jsonb_build_object('ok',true,'revision',new_revision);
 elsif p_action='publish' then
 if p_payload->>'confirmed' is distinct from 'true' or saved.revision is null or saved.revision is distinct from nullif(p_payload->>'expected_revision','')::uuid or saved.base is distinct from current_site then raise exception 'Draft or publication changed; reload' using errcode='23505';end if;
 insert into public.ls_site_revisions(payload,actor) values(current_site,auth.uid()) returning id into revision_id;
 update public.ls_site set about=saved.payload->>'about',faq=saved.payload->>'faq',contact=saved.payload->>'contact',professional=saved.payload->>'professional',promotion=saved.payload->>'promotion' where id;
 delete from ls_private.site_draft where id;
 insert into public.ls_audit(actor,action) values(auth.uid(),'cms_publish');
 return jsonb_build_object('ok',true,'previous_revision',revision_id);
 end if;
 raise exception 'Invalid CMS action';
end $$;
create or replace function public.ls_content() returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('about',about,'faq',faq,'contact',contact,'professional',professional,'promotion',promotion,'portfolio',(select coalesce(jsonb_agg(to_jsonb(p) order by sort_order),'[]'::jsonb) from public.ls_portfolio p where status='published')) from public.ls_site where id
$$;
revoke all on function public.ls_admin_cms(text,jsonb) from public,anon,authenticated;
grant execute on function public.ls_admin_cms(text,jsonb) to authenticated;
notify pgrst,'reload schema';
commit;
