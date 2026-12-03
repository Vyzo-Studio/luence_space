create table luence_membership_private.color9_review(
 color_id uuid primary key references luence_membership_private.color7_entries(id),
 evidence_key text not null unique,
 evidence jsonb not null,
 status text not null check(status in ('provisional','blocked','verified')),
 confirmed_version bigint,
 confirmation jsonb,
 confirmed_at timestamptz,
 confirmed_by uuid
);
alter table luence_membership_private.color9_review enable row level security;
revoke all on luence_membership_private.color9_review from public,anon,authenticated;
create function luence_membership_private.color9_import_review(p_rows jsonb) returns int language plpgsql set search_path='' as $$
declare x jsonb; d jsonb; v_id uuid; n int:=0; k text; existing uuid;
begin
 if jsonb_typeof(p_rows) is distinct from 'array' or jsonb_array_length(p_rows)>100 then raise exception 'Manifesto inválido';end if;
 perform pg_advisory_xact_lock(hashtextextended('luence-color7-create',0));
 for x in select value from jsonb_array_elements(p_rows) loop
  k:=x->>'key'; if coalesce(k,'') !~ '^[a-z0-9-]{1,80}$' or coalesce(x->>'status','') not in ('provisional','blocked') then raise exception 'Evidência inválida';end if;
  select color_id into existing from luence_membership_private.color9_review where evidence_key=k;
  if found then continue;end if;
  if (select count(*) from luence_membership_private.color7_entries)>=200 then raise exception 'Limite do catálogo atingido.';end if;
  d:=jsonb_build_object('title',x->>'title','brand',x->>'brand','family',x->>'family','finish',x->>'finish','effect','','collection',x->>'collection','description','','pairings','','bottle','','nail','','order',coalesce((select max((draft->>'order')::int) from luence_membership_private.color7_entries),0)+1,'visible',false,'archived',false,'featured',false,'looks','[]'::jsonb);
  perform luence_membership_private.color7_validate(d,false);
  insert into luence_membership_private.color7_entries(draft) values(d) returning id into v_id;
  insert into luence_membership_private.color9_review(color_id,evidence_key,evidence,status) values(v_id,k,x,x->>'status');
  n:=n+1;
 end loop;return n;
end;$$;
revoke all on function luence_membership_private.color9_import_review(jsonb) from public,anon,authenticated;
create function public.luence_color9_confirm(p_id uuid,p_version bigint,p_code text,p_identity text,p_rights text) returns void language plpgsql security definer set search_path='' as $$
declare e luence_membership_private.color7_entries%rowtype;
begin
 perform luence_membership_private.require_admin();
 select * into e from luence_membership_private.color7_entries where id=p_id for update;
 if not found or e.version is distinct from p_version then raise exception 'Versão desatualizada.';end if;
 if char_length(btrim(coalesce(p_code,''))) not between 1 and 100 or char_length(btrim(coalesce(p_identity,''))) not between 12 and 2000 or char_length(btrim(coalesce(p_rights,''))) not between 12 and 2000 then raise exception 'Informe código, evidência de identidade e autorização de ambas as fotos.';end if;
 if btrim(coalesce(e.draft->>'brand',''))='' or btrim(coalesce(e.draft->>'collection',''))='' or e.draft->>'bottle'='' or e.draft->>'nail'='' or e.draft->>'bottle'=e.draft->>'nail' then raise exception 'Informe marca, coleção e duas fotografias distintas.';end if;
 perform luence_membership_private.color7_validate(e.draft,true);
 insert into luence_membership_private.color9_review(color_id,evidence_key,evidence,status,confirmed_version,confirmation,confirmed_at,confirmed_by)
 values(p_id,'manual-'||p_id::text,'{}'::jsonb,'verified',p_version,jsonb_build_object('code',btrim(p_code),'identity',btrim(p_identity),'rights',btrim(p_rights)),now(),auth.uid())
 on conflict(color_id) do update set status='verified',confirmed_version=p_version,confirmation=excluded.confirmation,confirmed_at=now(),confirmed_by=auth.uid();
end;$$;
revoke all on function public.luence_color9_confirm(uuid,bigint,text,text,text) from public,anon,authenticated;
grant execute on function public.luence_color9_confirm(uuid,bigint,text,text,text) to authenticated;
CREATE OR REPLACE FUNCTION public.luence_color7_admin()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin perform luence_membership_private.require_admin();
 return coalesce((select jsonb_agg(jsonb_build_object('id',id,'draft',draft,'version',version,'published_version',published_version,'published_at',published_at,'updated_at',updated_at,'review',(select jsonb_build_object('status',r.status,'evidence',r.evidence,'confirmed_version',r.confirmed_version,'confirmation',r.confirmation) from luence_membership_private.color9_review r where r.color_id=color7_entries.id)) order by (draft->>'order')::int,id) from luence_membership_private.color7_entries),'[]'::jsonb);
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
 return e.version;
end;$function$;
