CREATE OR REPLACE FUNCTION luence_membership_private.cms6_validate(doc jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare w jsonb; c jsonb; k text; ids text[]:='{}'; cats text[]:='{}'; required text[]:=array['hero_title','hero_em','hero_description','hero_cta','hero_secondary','about_title','about_em','about_1','about_2','footer','portfolio_title','portfolio_em','portfolio_description'];
begin
 if jsonb_typeof(doc) is distinct from 'object' or octet_length(doc::text)>300000 or jsonb_typeof(doc->'works') is distinct from 'array' or jsonb_typeof(doc->'categories') is distinct from 'array' or jsonb_typeof(doc->'content') is distinct from 'object' then raise exception 'Documento inválido.';end if;
 if exists(select 1 from jsonb_object_keys(doc) x where x not in ('works','categories','content')) then raise exception 'Campos desconhecidos.';end if;
 if jsonb_array_length(doc->'works')>100 or jsonb_array_length(doc->'categories')>30 then raise exception 'Limite do catálogo excedido.';end if;
 for c in select value from jsonb_array_elements(doc->'categories') loop
  if jsonb_typeof(c) is distinct from 'object' or jsonb_typeof(c->'id') is distinct from 'string' or jsonb_typeof(c->'name') is distinct from 'string' or exists(select 1 from jsonb_object_keys(c) x where x not in ('id','name')) then raise exception 'Categoria inválida.';end if;
  if coalesce(c->>'id','') !~ '^[a-z0-9-]{1,64}$' or c->>'id'='todos' or c->>'id'=any(cats) or char_length(btrim(coalesce(c->>'name',''))) not between 1 and 60 then raise exception 'Categoria inválida.';end if;
  cats:=array_append(cats,c->>'id');
 end loop;
 for w in select value from jsonb_array_elements(doc->'works') loop
  if jsonb_typeof(w) is distinct from 'object' or exists(select 1 from jsonb_object_keys(w) x where x not in ('id','title','caption','alt','image','description','categories','featured','visible','archived','order','service')) then raise exception 'Campos de trabalho inválidos.';end if;
  foreach k in array array['id','title','caption','alt','image','description','service'] loop if jsonb_typeof(w->k) is distinct from 'string' then raise exception 'Campo de trabalho inválido: %',k;end if;end loop;
  if jsonb_typeof(w->'order') is distinct from 'number' then raise exception 'Ordem inválida.';end if;
  if coalesce(w->>'id','') !~ '^[a-z0-9-]{1,64}$' or w->>'id'=any(ids) or char_length(btrim(coalesce(w->>'title',''))) not between 1 and 100 or char_length(btrim(coalesce(w->>'alt',''))) not between 1 and 250 or char_length(coalesce(w->>'caption',''))>200 or char_length(coalesce(w->>'description',''))>2000 or (coalesce(w->>'image','') not in ('luence-portfolio-01-french-gold.webp','luence-portfolio-02-white-glow.webp','luence-portfolio-03-pearl-champagne.webp','luence-portfolio-04-taupe-classic.webp','luence-portfolio-05-lilac-chrome.webp','luence-portfolio-06-soft-pink-glitter.webp','luence-portfolio-07-sea-nail-art.webp','luence-portfolio-08-soft-pink-clean.webp') and not exists(select 1 from luence_membership_private.color7_assets a where 'asset:'||a.id::text=w->>'image')) then raise exception 'Trabalho inválido ou foto não autorizada.';end if;
  if jsonb_typeof(w->'visible') is distinct from 'boolean' or jsonb_typeof(w->'archived') is distinct from 'boolean' or jsonb_typeof(w->'featured') is distinct from 'boolean' or coalesce(w->>'order','') !~ '^[0-9]{1,3}$' or jsonb_typeof(w->'categories') is distinct from 'array' then raise exception 'Metadados inválidos.';end if;
  if jsonb_array_length(w->'categories')=0 or exists(select 1 from jsonb_array_elements(w->'categories') x where jsonb_typeof(x)<>'string') or exists(select 1 from jsonb_array_elements_text(w->'categories') x where not(x=any(cats))) then raise exception 'Categoria inexistente.';end if;
  if coalesce(w->>'service','')<>'' and not exists(select 1 from public.luence_services s where s.id=w->>'service' and s.active) then raise exception 'Serviço relacionado indisponível.';end if;
  ids:=array_append(ids,w->>'id');
 end loop;
 foreach k in array required loop
  if jsonb_typeof(doc->'content'->k) is distinct from 'string' or char_length(btrim(doc->'content'->>k)) not between 1 and 2000 then raise exception 'Texto obrigatório inválido: %',k;end if;
 end loop;
 if exists(select 1 from jsonb_object_keys(doc->'content') x where not(x=any(required))) then raise exception 'Campo de conteúdo desconhecido.';end if;
end;$function$;

CREATE OR REPLACE FUNCTION public.luence_color7_image(p_id uuid)
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare allowed boolean;
begin
 allowed:=coalesce(public.luence_is_admin(),false) or exists(select 1 from luence_membership_private.color7_entries e where e.published is not null and (e.published->>'visible')::boolean and not (e.published->>'archived')::boolean and p_id::text in (e.published->>'bottle',e.published->>'nail'));
 allowed:=allowed or exists(select 1 from luence_membership_private.cms6_state s cross join lateral jsonb_array_elements(s.published->'works') w where (w->>'visible')::boolean and not (w->>'archived')::boolean and w->>'image'='asset:'||p_id::text);
 if not allowed then return null;end if;
 return (select replace(encode(jpeg,'base64'),E'\n','') from luence_membership_private.color7_assets where id=p_id);
end;$function$;

CREATE OR REPLACE FUNCTION public.luence_color7_store_image(p_actor uuid, p_jpeg text, p_width integer, p_height integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare b bytea; v uuid;
begin
 if not exists(select 1 from public.luence_admin_users where user_id=p_actor) then raise exception 'Acesso não autorizado.' using errcode='42501';end if;
 if length(p_jpeg)>470000 then raise exception 'Imagem excede limite.';end if;
 b:=decode(p_jpeg,'base64');
 if substring(b from 1 for 3)<>decode('ffd8ff','hex') or substring(b from octet_length(b)-1 for 2)<>decode('ffd9','hex') then raise exception 'JPEG inválido.';end if;
 perform pg_advisory_xact_lock(hashtextextended('luence-color7-assets',0));
 select id into v from luence_membership_private.color7_assets where sha256(jpeg)=sha256(b) and jpeg=b limit 1;
 if found then return v;end if;
 if (select count(*) from luence_membership_private.color7_assets)>=400 then raise exception 'Limite de imagens atingido. Solicite revisão do acervo.';end if;
 insert into luence_membership_private.color7_assets(jpeg,width,height,actor) values(b,p_width,p_height,p_actor) returning id into v;return v;
end;$function$;

CREATE OR REPLACE FUNCTION public.luence_color7_public()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select coalesce(jsonb_agg(jsonb_build_object('id',id,'data',jsonb_set(published,'{looks}',coalesce((select jsonb_agg(lk) from jsonb_array_elements_text(published->'looks') lk where exists(select 1 from luence_membership_private.cms6_state s cross join lateral jsonb_array_elements(s.published->'works') w where w->>'id'=lk and (w->>'visible')::boolean and not (w->>'archived')::boolean)),'[]'::jsonb)),'version',published_version) order by (published->>'order')::int,id),'[]'::jsonb) from luence_membership_private.color7_entries where published is not null and (published->>'visible')::boolean and not (published->>'archived')::boolean
$function$;
