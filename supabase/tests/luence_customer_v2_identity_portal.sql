begin;
do $test$
declare a uuid:=gen_random_uuid(); b uuid:=gen_random_uuid(); c uuid; x uuid; blocked boolean;
begin
 if luence_membership_private.normalize_br_phone('(61) 99999-9999')<>'+5561999999999' or luence_membership_private.normalize_br_phone('+55 61 99999-9999')<>'+5561999999999' then raise exception 'normalization failed';end if;
 foreach x in array array[a,b] loop
 insert into auth.users(id,email,email_confirmed_at) values(x,x||'@luence-cxqa.invalid',case when x=a then now() end);
 end loop;
 perform set_config('request.jwt.claim.sub',a::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
 c:=public.luence_membership_register_profile('Cliente QA','+55 (61) 99999-9999');
 if public.luence_membership_register_profile('Cliente QA editado','61999999999')<>c then raise exception 'profile identity changed';end if;
 if (public.luence_membership_me()->'profile'->>'id')::uuid<>c or public.luence_membership_me()->>'identity_kind'<>'email' then raise exception 'account read failed';end if;
 blocked:=false;begin perform public.luence_membership_register_profile('Cliente QA','61abc999999999');exception when others then blocked:=true;end;if not blocked then raise exception 'invalid letters accepted';end if;
 blocked:=false;begin perform luence_membership_private.normalize_br_phone('00999999999');exception when others then blocked:=true;end;if not blocked then raise exception 'invalid DDD accepted';end if;
 perform set_config('request.jwt.claim.sub',b::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',b,'role','authenticated')::text,true);
 blocked:=false;begin perform public.luence_membership_register_profile('Cliente QA 2','61999999999');exception when insufficient_privilege then blocked:=true;end;if not blocked then raise exception 'unverified identity accepted';end if;
 update auth.users set email_confirmed_at=now() where id=b;
 if public.luence_membership_me()->'profile'<>'null'::jsonb then raise exception 'cross-account data leak';end if;
 if public.luence_membership_register_profile('Cliente QA 2','61999999999')=c then raise exception 'phone merged accounts';end if;
end;$test$;
select 'customer identity and privacy checks passed' as result;
rollback;