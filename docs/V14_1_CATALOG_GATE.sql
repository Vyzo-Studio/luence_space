-- Luence-only retirement gate; apply after verified frontend release. No row changes or HAUS/Auth settings.
CREATE OR REPLACE FUNCTION public.luence_color7_image(p_id uuid)
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare allowed boolean;
begin
 allowed:=coalesce(public.luence_is_admin(),false);
 allowed:=allowed or exists(select 1 from luence_membership_private.cms6_state s cross join lateral jsonb_array_elements(s.published->'works') w where (w->>'visible')::boolean and not (w->>'archived')::boolean and w->>'image'='asset:'||p_id::text);
 if not allowed then return null;end if;
 return (select replace(encode(jpeg,'base64'),E'\n','') from luence_membership_private.color7_assets where id=p_id);
end;$function$
;
REVOKE EXECUTE ON FUNCTION public.luence_color7_public() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.luence_color7_admin() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.luence_color7_publish(uuid,bigint) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.luence_color7_save(uuid,bigint,jsonb) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.luence_color9_book_guest(text,text,text,date,time,uuid) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.luence_color9_book_member(uuid,uuid,text,date,time,uuid) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.luence_color9_confirm(uuid,bigint,text,text,text) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.luence_color9_import(jsonb) FROM PUBLIC, anon, authenticated;
