alter table luence_membership_private.color9_review add column identity_key text, add column published_code text;
create unique index color9_unique_identity on luence_membership_private.color9_review(identity_key) where identity_key is not null;
create function public.luence_color9_import(p_rows jsonb) returns integer language plpgsql security definer set search_path='' as $$
declare x jsonb; k text;
begin
 perform luence_membership_private.require_admin();
 if jsonb_typeof(p_rows) is distinct from 'array' or jsonb_array_length(p_rows) not between 1 and 100 or octet_length(p_rows::text)>250000 then raise exception 'Manifesto inválido ou muito grande.';end if;
 for x in select value from jsonb_array_elements(p_rows) loop
  if jsonb_typeof(x) is distinct from 'object' then raise exception 'Linha inválida.';end if;
  foreach k in array array['key','title','brand','collection','code','family','finish','evidence','confidence','reason','status'] loop
   if jsonb_typeof(x->k) is distinct from 'string' then raise exception 'Campo inválido: %',k;end if;
  end loop;
  if char_length(x->>'evidence')>2000 or char_length(x->>'reason')>2000 or jsonb_typeof(x->'sources') is distinct from 'array' then raise exception 'Evidência inválida.';end if;
 end loop;
 return luence_membership_private.color9_import_review(p_rows);
end;$$;
revoke all on function public.luence_color9_import(jsonb) from public,anon,authenticated;
grant execute on function public.luence_color9_import(jsonb) to authenticated;
CREATE OR REPLACE FUNCTION public.luence_color9_confirm(p_id uuid, p_version bigint, p_code text, p_identity text, p_rights text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare e luence_membership_private.color7_entries%rowtype;
begin
 perform luence_membership_private.require_admin();
 select * into e from luence_membership_private.color7_entries where id=p_id for update;
 if not found or e.version is distinct from p_version then raise exception 'Versão desatualizada.';end if;
 if char_length(btrim(coalesce(p_code,''))) not between 1 and 100 or char_length(btrim(coalesce(p_identity,''))) not between 12 and 2000 or char_length(btrim(coalesce(p_rights,''))) not between 12 and 2000 then raise exception 'Informe código, evidência de identidade e autorização de ambas as fotos.';end if;
 if btrim(coalesce(e.draft->>'brand',''))='' or btrim(coalesce(e.draft->>'collection',''))='' or e.draft->>'bottle'='' or e.draft->>'nail'='' or e.draft->>'bottle'=e.draft->>'nail' then raise exception 'Informe marca, coleção e duas fotografias distintas.';end if;
 perform luence_membership_private.color7_validate(e.draft,true);
 insert into luence_membership_private.color9_review(color_id,evidence_key,evidence,status,confirmed_version,confirmation,confirmed_at,confirmed_by,identity_key)
 values(p_id,'manual-'||p_id::text,'{}'::jsonb,'verified',p_version,jsonb_build_object('code',btrim(p_code),'identity',btrim(p_identity),'rights',btrim(p_rights)),now(),auth.uid(),lower(regexp_replace(btrim(e.draft->>'brand'),'\s+',' ','g'))||'|'||lower(regexp_replace(btrim(e.draft->>'collection'),'\s+',' ','g'))||'|'||lower(btrim(p_code)))
 on conflict(color_id) do update set status='verified',confirmed_version=p_version,confirmation=excluded.confirmation,confirmed_at=now(),confirmed_by=auth.uid(),identity_key=excluded.identity_key;
end;$function$;

CREATE OR REPLACE FUNCTION public.luence_color7_publish(p_id uuid, p_version bigint)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare e luence_membership_private.color7_entries%rowtype;
begin perform luence_membership_private.require_admin();
 select * into e from luence_membership_private.color7_entries where id=p_id for update;
 if not found or e.version is distinct from p_version then raise exception 'Versão desatualizada.';end if;
 perform luence_membership_private.color7_validate(e.draft,true);
 if (e.draft->>'visible')::boolean and not (e.draft->>'archived')::boolean then
  if e.draft->>'bottle'=e.draft->>'nail' then raise exception 'As fotografias devem ser distintas.';end if;
  if not exists(select 1 from luence_membership_private.color9_review r where r.color_id=e.id and r.status='verified' and r.confirmed_version=e.version) then raise exception 'Confirme a identidade e os direitos das fotos desta versão antes de publicar.';end if;
 end if;
 update luence_membership_private.color7_entries set published=draft,published_version=version,published_at=now() where id=p_id;
 update luence_membership_private.color9_review set published_code=case when (e.draft->>'visible')::boolean and not (e.draft->>'archived')::boolean then confirmation->>'code' else published_code end where color_id=e.id;
 return e.version;
end;$function$;

CREATE OR REPLACE FUNCTION public.luence_color7_public()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select coalesce(jsonb_agg(jsonb_build_object('id',id,'data',jsonb_set(published,'{looks}',coalesce((select jsonb_agg(lk) from jsonb_array_elements_text(published->'looks') lk where exists(select 1 from luence_membership_private.cms6_state s cross join lateral jsonb_array_elements(s.published->'works') w where w->>'id'=lk and (w->>'visible')::boolean and not (w->>'archived')::boolean)),'[]'::jsonb)),'version',published_version,'code',(select r.published_code from luence_membership_private.color9_review r where r.color_id=color7_entries.id)) order by (published->>'order')::int,id),'[]'::jsonb) from luence_membership_private.color7_entries where published is not null and (published->>'visible')::boolean and not (published->>'archived')::boolean
$function$;
