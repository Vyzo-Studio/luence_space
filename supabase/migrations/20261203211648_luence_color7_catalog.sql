create table luence_membership_private.color7_assets(
 id uuid primary key default gen_random_uuid(), jpeg bytea not null check(octet_length(jpeg) between 4 and 350000), width int not null check(width between 1 and 1600), height int not null check(height between 1 and 1600), created_at timestamptz not null default now(), actor uuid not null
);
create table luence_membership_private.color7_entries(
 id uuid primary key default gen_random_uuid(), draft jsonb not null, published jsonb, version bigint not null default 1, published_version bigint, updated_at timestamptz not null default now(), published_at timestamptz
);
alter table luence_membership_private.color7_assets enable row level security;
alter table luence_membership_private.color7_entries enable row level security;
revoke all on luence_membership_private.color7_assets,luence_membership_private.color7_entries from public,anon,authenticated;
create function luence_membership_private.color7_validate(d jsonb, p_publish boolean) returns void language plpgsql set search_path='' as $$
declare k text; a text; look text; maxlen integer;
begin
 if jsonb_typeof(d) is distinct from 'object' or octet_length(d::text)>16000 then raise exception 'Dados da cor inválidos.';end if;
 if exists(select 1 from jsonb_object_keys(d) x where x not in ('title','brand','family','finish','effect','collection','description','pairings','bottle','nail','order','visible','archived','featured','looks')) then raise exception 'Campo desconhecido.';end if;
 foreach k in array array['title','brand','family','finish','effect','collection','description','pairings','bottle','nail'] loop
  maxlen:=case when k in ('description','pairings') then 1000 else 100 end;
  if jsonb_typeof(d->k) is distinct from 'string' or char_length(d->>k)>maxlen then raise exception 'Campo inválido: %',k;end if;
 end loop;
 if btrim(d->>'title')='' or btrim(d->>'family')='' or btrim(d->>'finish')='' then raise exception 'Informe nome, família e acabamento.';end if;
 if jsonb_typeof(d->'order') is distinct from 'number' or coalesce(d->>'order','') !~ '^[0-9]{1,4}$' or jsonb_typeof(d->'visible') is distinct from 'boolean' or jsonb_typeof(d->'archived') is distinct from 'boolean' or jsonb_typeof(d->'featured') is distinct from 'boolean' or jsonb_typeof(d->'looks') is distinct from 'array' then raise exception 'Metadados inválidos.';end if;
 if jsonb_array_length(d->'looks')>100 then raise exception 'Muitos vínculos.';end if;
 for look in select jsonb_array_elements_text(d->'looks') loop
  if look !~ '^[a-z0-9-]{1,64}$' or not exists(select 1 from luence_membership_private.cms6_state s cross join lateral jsonb_array_elements(s.draft->'works') w where w->>'id'=look) then raise exception 'Trabalho do portfólio inexistente.';end if;
 end loop;
 foreach k in array array['bottle','nail'] loop
  a:=d->>k;
  if a='' then
   if p_publish and (d->>'visible')::boolean and not (d->>'archived')::boolean then raise exception 'As duas fotos são obrigatórias para publicar.';end if;
  elsif a !~ '^[a-f0-9-]{36}$' or not exists(select 1 from luence_membership_private.color7_assets where id::text=a) then raise exception 'Imagem inexistente.';end if;
 end loop;
end;$$;
revoke all on function luence_membership_private.color7_validate(jsonb,boolean) from public,anon,authenticated;
create function public.luence_color7_store_image(p_actor uuid,p_jpeg text,p_width int,p_height int) returns uuid language plpgsql security definer set search_path='' as $$
declare b bytea; v uuid;
begin
 if not exists(select 1 from public.luence_admin_users where user_id=p_actor) then raise exception 'Acesso não autorizado.' using errcode='42501';end if;
 if length(p_jpeg)>470000 then raise exception 'Imagem excede limite.';end if;
 b:=decode(p_jpeg,'base64');
 if substring(b from 1 for 3)<>decode('ffd8ff','hex') or substring(b from octet_length(b)-1 for 2)<>decode('ffd9','hex') then raise exception 'JPEG inválido.';end if;
 perform pg_advisory_xact_lock(hashtextextended('luence-color7-assets',0));
 if (select count(*) from luence_membership_private.color7_assets)>=400 then raise exception 'Limite de imagens atingido. Solicite revisão do acervo.';end if;
 insert into luence_membership_private.color7_assets(jpeg,width,height,actor) values(b,p_width,p_height,p_actor) returning id into v;return v;
end;$$;
create function public.luence_color7_image(p_id uuid) returns text language plpgsql stable security definer set search_path='' as $$
declare allowed boolean;
begin
 allowed:=coalesce(public.luence_is_admin(),false) or exists(select 1 from luence_membership_private.color7_entries e where e.published is not null and (e.published->>'visible')::boolean and not (e.published->>'archived')::boolean and p_id::text in (e.published->>'bottle',e.published->>'nail'));
 if not allowed then return null;end if;
 return (select replace(encode(jpeg,'base64'),E'\n','') from luence_membership_private.color7_assets where id=p_id);
end;$$;
create function public.luence_color7_public() returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',id,'data',published,'version',published_version) order by (published->>'order')::int,id),'[]'::jsonb) from luence_membership_private.color7_entries where published is not null and (published->>'visible')::boolean and not (published->>'archived')::boolean
$$;
create function public.luence_color7_admin() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin perform luence_membership_private.require_admin();
 return coalesce((select jsonb_agg(jsonb_build_object('id',id,'draft',draft,'version',version,'published_version',published_version,'published_at',published_at,'updated_at',updated_at) order by (draft->>'order')::int,id) from luence_membership_private.color7_entries),'[]'::jsonb);
end;$$;
create function public.luence_color7_save(p_id uuid,p_version bigint,p_document jsonb) returns bigint language plpgsql security definer set search_path='' as $$
declare v bigint; old luence_membership_private.color7_entries%rowtype;
begin perform luence_membership_private.require_admin();perform luence_membership_private.color7_validate(p_document,false);
 if p_id is null then raise exception 'Identificador obrigatório.';end if;
 if p_version=0 then
  perform pg_advisory_xact_lock(hashtextextended('luence-color7-create',0));
  select * into old from luence_membership_private.color7_entries where id=p_id;
  if found then if old.draft=p_document then return old.version;else raise exception 'Identificador já utilizado.';end if;end if;
  if (select count(*) from luence_membership_private.color7_entries)>=200 then raise exception 'Limite do catálogo atingido.';end if;
  insert into luence_membership_private.color7_entries(id,draft) values(p_id,p_document) returning version into v;
 else
  update luence_membership_private.color7_entries set draft=p_document,version=version+1,updated_at=now() where id=p_id and version=p_version returning version into v;
  if not found then raise exception 'Versão desatualizada. Recarregue antes de salvar.';end if;
 end if;return v;
end;$$;
create function public.luence_color7_publish(p_id uuid,p_version bigint) returns bigint language plpgsql security definer set search_path='' as $$
declare e luence_membership_private.color7_entries%rowtype;
begin perform luence_membership_private.require_admin();
 select * into e from luence_membership_private.color7_entries where id=p_id for update;
 if not found or e.version is distinct from p_version then raise exception 'Versão desatualizada.';end if;
 perform luence_membership_private.color7_validate(e.draft,true);
 update luence_membership_private.color7_entries set published=draft,published_version=version,published_at=now() where id=p_id;
 return e.version;
end;$$;
revoke all on function public.luence_color7_store_image(uuid,text,int,int),public.luence_color7_image(uuid),public.luence_color7_public(),public.luence_color7_admin(),public.luence_color7_save(uuid,bigint,jsonb),public.luence_color7_publish(uuid,bigint) from public,anon,authenticated;
grant execute on function public.luence_color7_store_image(uuid,text,int,int) to service_role;
grant execute on function public.luence_color7_image(uuid),public.luence_color7_public() to anon,authenticated;
grant execute on function public.luence_color7_admin(),public.luence_color7_save(uuid,bigint,jsonb),public.luence_color7_publish(uuid,bigint) to authenticated;
