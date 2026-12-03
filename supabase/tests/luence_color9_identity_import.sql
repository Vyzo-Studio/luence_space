begin;
select jsonb_array_length(public.luence_color7_public()) as public_colors;
select count(*) as private_review_count from luence_membership_private.color9_review;
do $qa$
begin
 if has_function_privilege('anon','public.luence_color9_import(jsonb)','execute') or has_table_privilege('authenticated','luence_membership_private.color9_review','select') then raise exception 'privacy failed';end if;
end;$qa$;
select 'color9 identity metadata and grants passed' as result;
rollback;