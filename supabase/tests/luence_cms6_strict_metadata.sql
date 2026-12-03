begin;
select luence_membership_private.cms6_validate(draft) from luence_membership_private.cms6_state;
do $qa$
declare d jsonb; blocked boolean:=false;
begin
 select draft into d from luence_membership_private.cms6_state;
 begin perform luence_membership_private.cms6_validate(jsonb_set(d,'{works,0,title}','123'));exception when others then blocked:=true;end;
 if not blocked then raise exception 'invalid title type accepted';end if;
 blocked:=false;
 begin perform luence_membership_private.cms6_validate(jsonb_set(d,'{categories,0,extra}','"private"'));exception when others then blocked:=true;end;
 if not blocked then raise exception 'unknown category field accepted';end if;
end;$qa$;
select 'CMS strict document validation passed' as result;
rollback;