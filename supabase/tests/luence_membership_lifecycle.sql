begin;
do $test$
declare a uuid:=gen_random_uuid();u uuid:=gen_random_uuid();u2 uuid:=gen_random_uuid();cid uuid;token text;pid uuid;mid uuid;renewed uuid;svc text;d date:=timezone('America/Sao_Paulo',now())::date;blocked boolean;rid uuid:=gen_random_uuid();
begin
 insert into auth.users(id,email,email_confirmed_at) values(a,a||'@luence-test.invalid',now()),(u,u||'@luence-test.invalid',now()),(u2,u2||'@luence-test.invalid',now());
 insert into public.luence_admin_users(user_id) values(a);
 perform set_config('request.jwt.claim.sub',a::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated')::text,true);
 cid:=public.luence_membership_admin_create_customer(rid,'Cliente QA','61999999999');
 if public.luence_membership_admin_create_customer(rid,'Cliente QA','61999999999')<>cid then raise exception 'duplicate customer';end if;
 token:=public.luence_membership_admin_invite(cid);
 select id into svc from public.luence_services where active order by id limit 1;
 pid:=public.luence_membership_admin_save_plan(null,'QA plano','',10000,30,jsonb_build_array(jsonb_build_object('service_id',svc,'quantity',4)),false,true);
 mid:=public.luence_membership_admin_assign(gen_random_uuid(),cid,pid,d);
 perform public.luence_membership_admin_pay(gen_random_uuid(),mid,10000,'pix',d);
 perform public.luence_membership_admin_set_cancelled(mid,true,'QA cancelamento');
 if (select status from luence_membership_private.contracts where id=mid)<>'cancelled' then raise exception 'cancel failed';end if;
 if (select sum(amount_cents) from luence_membership_private.payments where contract_id=mid)<>10000 then raise exception 'cancel modified cash';end if;
 perform public.luence_membership_admin_set_cancelled(mid,false,'QA restauração');
 if (select status from luence_membership_private.contracts where id=mid)<>'active' or luence_membership_private.balance(mid,svc)<>4 then raise exception 'restore failed';end if;
 rid:=gen_random_uuid();renewed:=public.luence_membership_admin_renew(rid,mid,pid,d+30);
 if public.luence_membership_admin_renew(rid,mid,pid,d+30)<>renewed or luence_membership_private.balance(renewed,svc)<>0 then raise exception 'renewal invalid';end if;
 perform set_config('request.jwt.claim.sub',u::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 if public.luence_membership_claim_invite(token)<>cid then raise exception 'invite claim failed';end if;
 if jsonb_array_length(public.luence_membership_me()->'contracts')<>2 then raise exception 'linked contracts missing';end if;
 perform set_config('request.jwt.claim.sub',u2::text,true);perform set_config('request.jwt.claims',jsonb_build_object('sub',u2,'role','authenticated')::text,true);
 blocked:=false;begin perform public.luence_membership_claim_invite(token);exception when others then blocked:=true;end;if not blocked then raise exception 'token reused';end if;
 if jsonb_array_length(public.luence_membership_me()->'contracts')<>0 then raise exception 'link leak';end if;
end $test$;
rollback;
