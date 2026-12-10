-- Candidate for real Supabase QA only; apply after rebuild.sql. No public bucket.
begin;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('luence-private-media','luence-private-media',false,12582912,array['image/jpeg','image/png'])
on conflict(id) do nothing;
-- Restrictive policies prevent any pre-existing permissive policy from exposing this bucket.
create policy ls_private_media_no_client_read on storage.objects as restrictive for select to anon,authenticated using(bucket_id<>'luence-private-media');
create policy ls_private_media_no_client_insert on storage.objects as restrictive for insert to anon,authenticated with check(bucket_id<>'luence-private-media');
create policy ls_private_media_no_client_update on storage.objects as restrictive for update to anon,authenticated using(bucket_id<>'luence-private-media') with check(bucket_id<>'luence-private-media');
create policy ls_private_media_no_client_delete on storage.objects as restrictive for delete to anon,authenticated using(bucket_id<>'luence-private-media');

create function public.ls_media_register(p_actor uuid,p_id uuid,p_kind text,p_original_mime text,p_original_size bigint,p_meta jsonb,p_public_url text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare c uuid;look uuid;
begin
 if (auth.jwt()->>'role') is distinct from 'service_role' then raise exception 'Service only' using errcode='42501';end if;
 if not exists(select 1 from auth.users where id=p_actor and email_confirmed_at is not null) then raise exception 'Verified user required';end if;
 if p_meta->>'consent' is distinct from 'true' then raise exception 'Explicit consent required';end if;
 perform ls_private.require_feature('media');perform ls_private.lock_studio();
 if p_kind='portfolio' and not exists(select 1 from public.luence_admin_users where user_id=p_actor) then raise exception 'Admin required' using errcode='42501';end if;
 insert into public.ls_media(id,owner_user_id,kind,original_path,image_path,thumb_path,original_mime,original_size,consent_at)
 values(p_id,p_actor,p_kind,p_id::text||'/original.'||case when p_original_mime='image/png' then 'png' else 'jpg' end,p_id::text||'/image.jpg',p_id::text||'/thumb.jpg',p_original_mime,p_original_size,now());
 if p_kind='portfolio' then
  if nullif(trim(p_meta->>'title'),'') is null or nullif(trim(p_meta->>'alt'),'') is null then raise exception 'Title and alt required';end if;
  if nullif(p_meta->>'replace_id','') is not null then
   look:=(p_meta->>'replace_id')::uuid;
   if not exists(select 1 from public.ls_portfolio where id=look) then raise exception 'Look not found';end if;
   insert into public.ls_portfolio_revisions(look_id,payload,actor) select id,to_jsonb(p),p_actor from public.ls_portfolio p where id=look;
   if exists(select 1 from public.ls_portfolio where id=look and status='published') then
    insert into public.ls_portfolio_pending(look_id,payload,actor)
    values(look,jsonb_build_object('media_id',p_id,'image_url',p_public_url,'title',p_meta->>'title','alt',p_meta->>'alt','caption',coalesce(p_meta->>'caption',''),'category',coalesce(p_meta->>'category',''),'service_id',nullif(p_meta->>'service_id',''),'sort_order',coalesce((p_meta->>'sort_order')::integer,0)),p_actor)
    on conflict(look_id) do update set payload=excluded.payload,actor=excluded.actor,updated_at=now();
   else
    update public.ls_portfolio set media_id=p_id,image_url=p_public_url,title=p_meta->>'title',alt=p_meta->>'alt',caption=coalesce(p_meta->>'caption',''),category=coalesce(p_meta->>'category',''),service_id=nullif(p_meta->>'service_id',''),sort_order=coalesce((p_meta->>'sort_order')::integer,0),status='draft' where id=look;
    delete from public.ls_portfolio_pending where look_id=look;
   end if;
  else
   insert into public.ls_portfolio(title,alt,caption,category,image_url,media_id,service_id,sort_order) values(p_meta->>'title',p_meta->>'alt',coalesce(p_meta->>'caption',''),coalesce(p_meta->>'category',''),p_public_url,p_id,nullif(p_meta->>'service_id',''),coalesce((p_meta->>'sort_order')::integer,0)) returning id into look;
  end if;
 else
  select id into c from public.ls_customers where user_id=p_actor;
  if c is null then raise exception 'Customer profile required';end if;
  insert into public.ls_inspiration(customer_id,media_id,description) values(c,p_id,coalesce(p_meta->>'description','')) returning id into look;
 end if;
 insert into public.ls_audit(actor,action,target) values(p_actor,'media_register_'||p_kind,look);
 return jsonb_build_object('ok',true,'id',look,'media_id',p_id);
end$$;
create function public.ls_media_lookup(p_id uuid,p_actor uuid,p_admin boolean,p_thumb boolean) returns text
language sql stable security definer set search_path='' as $$
 select case when p_thumb then m.thumb_path else m.image_path end from public.ls_media m
 where m.id=p_id and (
   (m.kind='portfolio' and exists(select 1 from public.ls_portfolio p where p.media_id=m.id and p.status='published'))
   or (p_admin and exists(select 1 from public.luence_admin_users a where a.user_id=p_actor))
   or (m.kind='inspiration' and m.owner_user_id=p_actor and exists(select 1 from public.ls_inspiration i where i.media_id=m.id and i.removed_at is null)))
$$;
revoke all on function public.ls_media_register(uuid,uuid,text,text,bigint,jsonb,text),public.ls_media_lookup(uuid,uuid,boolean,boolean) from public,anon,authenticated;
grant execute on function public.ls_media_register(uuid,uuid,text,text,bigint,jsonb,text),public.ls_media_lookup(uuid,uuid,boolean,boolean) to service_role;
commit;
