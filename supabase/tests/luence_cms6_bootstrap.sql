begin;
select luence_membership_private.cms6_validate(draft) from luence_membership_private.cms6_state;
do $qa$
declare d jsonb; b boolean:=false;
begin
 select draft into d from luence_membership_private.cms6_state;
 if jsonb_array_length(public.luence_cms6_public()->'works')<>8 then raise exception 'bootstrap incorrect';end if;
 begin perform luence_membership_private.cms6_validate(jsonb_set(d,'{works,0,image}','"bad.svg"'));exception when others then b:=true;end;
 if not b then raise exception 'unsafe asset allowed';end if;
end;$qa$;
set local role anon;
select jsonb_array_length(public.luence_cms6_public()->'works') as public_count;
reset role;
select 'cms6 bootstrap validation passed' as result;
rollback;