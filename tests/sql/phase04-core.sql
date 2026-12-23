\set ON_ERROR_STOP on
begin;
insert into auth.users values
 ('44000000-0000-4000-8000-000000000001',now(),'{"full_name":"QA admin","phone":"+5561999800001"}'),
 ('44000000-0000-4000-8000-000000000002',now(),'{"full_name":"QA client","phone":"+5561999800002"}');
insert into public.luence_admin_users(user_id) values('44000000-0000-4000-8000-000000000001');
update public.ls_release_flags set admin_enabled=true,account_enabled=true,booking_enabled=true,commercial_enabled=true where id;
update public.ls_schedule set anchor='2026-12-01',start_time='08:00',end_time='18:30',step=30,horizon=30,hold=5,release_ready=false where id;
update public.ls_business_settings set confirmed=true where id;
insert into ls_private.intake_policy(id,terms,privacy_notice,responsible) values(true,'Synthetic fixture policy only, not production.','Synthetic fixture privacy only, not production.','44000000-0000-4000-8000-000000000001');
insert into public.ls_customers(id,user_id,full_name,phone) values('44000000-0000-4000-8000-000000000003','44000000-0000-4000-8000-000000000002','QA Client','+5561999800002');
insert into ls_private.intake(customer_id,first_name,last_name,policy_version,answer,health_consent) select '44000000-0000-4000-8000-000000000003','QA','Client',version,'no',true from ls_private.intake_policy;
select set_config('request.jwt.claim.sub','44000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"aal":"aal1"}',true);
set local role authenticated;
do $$begin begin perform public.ls_admin_services();raise exception 'AAL1 access allowed';exception when insufficient_privilege then null;end;end$$;
reset role;
select set_config('request.jwt.claims','{"aal":"aal2","amr":[{"method":"recovery"},{"method":"totp"}]}',true);
set local role authenticated;
do $$begin
 if (public.ls_admin_access()->>'allowed')::boolean then raise exception 'Recovery auth allowed admin';end if;
 begin perform public.ls_admin_services();raise exception 'Recovery AAL2 bypass';exception when insufficient_privilege then null;end;
end $$;
reset role;
select set_config('request.jwt.claims','{"aal":"aal2","amr":[{"method":"password"},{"method":"totp"}]}',true);
set local role authenticated;
do $$declare d date; b uuid; r jsonb; req uuid:=gen_random_uuid(); pr uuid:=gen_random_uuid(); begin
 select x::date into d from generate_series((now() at time zone 'America/Sao_Paulo')::date+1,(now() at time zone 'America/Sao_Paulo')::date+10,interval '1 day') x
 where (extract(day from x)::int%2)=mod((extract(year from x)::int-2026)*12+extract(month from x)::int-12,2) order by x limit 1;
 if not exists(select 1 from jsonb_array_elements(public.ls_admin_slots(d,'molde-f1')) x where x->>'start_time'='16:00') then raise exception 'Admin closed agenda unavailable';end if;
 if jsonb_array_length(public.ls_slots('molde-f1',d))<>0 then raise exception 'Public release bypass';end if;
 r:=public.ls_admin_core('manual_booking',jsonb_build_object('customer_id','44000000-0000-4000-8000-000000000003','service_id','molde-f1','day',d,'start_time','08:00','request_id',gen_random_uuid(),'intake_reconfirmed',true));b:=(r->>'id')::uuid;
 if jsonb_array_length(public.ls_admin_calendar(d,d,'molde-f1')->'days'->0->'bookings')<>1 then raise exception 'Manual booking invisible';end if;
 r:=public.ls_admin_calendar(d,d,'molde-f1')->'days'->0; if (r->>'slot_count')::integer<>jsonb_array_length(r->'slots') or (r->'slots') ? '08:00' then raise exception 'Timeline does not match authoritative free starts';end if;
 begin perform public.ls_admin_core('reschedule',jsonb_build_object('id',b,'day',d,'start_time','18:00','expected_day',d,'expected_start','08:00','request_id',req,'intake_reconfirmed',true));raise exception 'Invalid move accepted';exception when unique_violation then null;end;
 if public.ls_admin_booking_detail(b)->'booking'->>'start_time'<>'08:00:00' then raise exception 'Original appointment lost';end if;
 perform public.ls_admin_core('reschedule',jsonb_build_object('id',b,'day',d,'start_time','14:00','expected_day',d,'expected_start','08:00','request_id',req,'intake_reconfirmed',true));
 perform public.ls_admin_core('reschedule',jsonb_build_object('id',b,'day',d,'start_time','14:00','expected_day',d,'expected_start','08:00','request_id',req,'intake_reconfirmed',true));
 if public.ls_admin_booking_detail(b)->'booking'->>'end_time'<>'16:30:00' then raise exception 'Snapshot lost';end if;
 if jsonb_array_length(public.ls_admin_booking_detail(b)->'changes')<>1 then raise exception 'Duplicate history';end if;
 if not exists(select 1 from jsonb_array_elements(public.ls_admin_outbox()->'events') x where x->>'kind'='reschedule' and x->>'state'='awaiting_provider') then raise exception 'Missing outbox event';end if;
 begin perform public.ls_admin_rule_action('break_save',jsonb_build_object('weekdays',jsonb_build_array(0,1,2,3,4,5,6),'first_day',d,'last_day',d,'start_time','14:00','end_time','15:00'));raise exception 'Conflict accepted';exception when unique_violation then null;end;
 perform public.ls_admin_core('staff_note',jsonb_build_object('id',b,'note','private synthetic note'));
 if public.ls_admin_booking_detail(b)->>'staff_note'<>'private synthetic note' then raise exception 'Missing note';end if;
 perform public.ls_admin_payment('booking_receipt',jsonb_build_object('booking_id',b,'agreed_cents',8500,'amount_cents',1000,'method','credit_card','verified_payment',true,'request_id',pr));
 perform public.ls_admin_payment('booking_receipt',jsonb_build_object('booking_id',b,'agreed_cents',8500,'amount_cents',1000,'method','credit_card','verified_payment',true,'request_id',pr));
 if (public.ls_admin_booking_detail(b)->'receipts'->0->>'method')<>'credit_card' or jsonb_array_length(public.ls_admin_booking_detail(b)->'receipts')<>1 then raise exception 'Payment method or idempotency failed';end if;
 if (public.ls_admin_overview()->>'received_today')::integer<>1000 then raise exception 'Dashboard receipt wrong';end if;
 if (public.ls_admin_customers('QA',0,25)->>'total')::int<>1 then raise exception 'CRM count wrong';end if;
 perform public.ls_admin_account_terms('Synthetic account terms version. Never production text.','Synthetic account privacy version. Never production text.',true);
end $$;
reset role;
select set_config('request.jwt.claim.sub','44000000-0000-4000-8000-000000000002',true);
select set_config('request.jwt.claims','{"aal":"aal1"}',true);
set local role authenticated;
do $$begin
 begin perform public.ls_account();raise exception 'Account terms bypass';exception when insufficient_privilege then null;end;
 perform public.ls_account_terms_accept((public.ls_account_terms()->>'version')::uuid);
 perform public.ls_account_terms_accept((public.ls_account_terms()->>'version')::uuid);
 if not (public.ls_account_terms()->>'accepted')::boolean then raise exception 'Terms acceptance missing';end if;
 if public.ls_account()::text like '%private synthetic note%' then raise exception 'Leaked staff note';end if;
 if not exists(select 1 from jsonb_array_elements(public.ls_customer_options('read')->'notices') x where x->>'title'='Atendimento remarcado') then raise exception 'Missing owned customer notice';end if;
 begin perform public.ls_admin_rules();raise exception 'Unauthorized rule access';exception when insufficient_privilege then null;end;
end$$;
reset role;
select set_config('request.jwt.claim.sub','44000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"aal":"aal2","amr":[{"method":"password"},{"method":"totp"}]}',true);
set local role authenticated;
do $$begin
 if (public.ls_admin_customers_filtered(p_filter=>'linked')->>'total')::int<>1 then raise exception 'Customer filter mismatch';end if;
 perform public.ls_admin_customer_note('44000000-0000-4000-8000-000000000003','Synthetic private CRM note');
 if public.ls_admin_customer_detail('44000000-0000-4000-8000-000000000003')->>'staff_note'<>'Synthetic private CRM note' then raise exception 'CRM note not persisted';end if;
end$$;
reset role;
update public.ls_release_flags set media_enabled=true where id;
insert into public.ls_customers(id,full_name,phone) values('44000000-0000-4000-8000-000000000009','QA Offline','+5561999800009');
insert into public.ls_portfolio(id,title,alt,image_url,status) values
 ('44000000-0000-4000-8000-000000000011','QA published','QA image','https://vyzo-studio.github.io/luence_space/assets/look-01.webp','published'),
 ('44000000-0000-4000-8000-000000000012','QA draft','QA draft','https://vyzo-studio.github.io/luence_space/assets/look-02.webp','draft');
set local role authenticated;
do $$declare e uuid; d date; r jsonb; b uuid; price int; begin
 e:=(public.ls_admin_extra_save('{"name":"QA extra","description":"QA only","price_cents":500,"duration_minutes":30,"primary_ids":["molde-f1"],"weekdays":[0,1,2,3,4,5,6],"start_time":"08:00","end_time":"18:30","active":true}'::jsonb)->>'id')::uuid;
 if jsonb_array_length(public.ls_extras('molde-f1'))<>1 then raise exception 'Missing extra';end if;
 select x::date into d from generate_series((now() at time zone 'America/Sao_Paulo')::date+20,(now() at time zone 'America/Sao_Paulo')::date+24,interval '1 day') x
 where (extract(day from x)::int%2)=mod((extract(year from x)::int-2026)*12+extract(month from x)::int-12,2) order by x limit 1;
 r:=public.ls_admin_core('manual_booking',jsonb_build_object('customer_id','44000000-0000-4000-8000-000000000003','service_id','molde-f1','day',d,'start_time','08:00','request_id',gen_random_uuid(),'intake_reconfirmed',true,'extra_ids',jsonb_build_array(e)));
 b:=(r->>'id')::uuid;
 if jsonb_array_length(public.ls_admin_booking_detail(b)->'booking'->'extras_snapshot')<>1 then raise exception 'Extra snapshot missing';end if;
 perform public.ls_admin_offline_intake('44000000-0000-4000-8000-000000000009','record',jsonb_build_object('version',public.ls_admin_offline_intake('44000000-0000-4000-8000-000000000009','read')->>'version','receipt_reference','QA-ONLY-002','identity_verified',true,'age_confirmed',true,'terms_acknowledged',true,'privacy_acknowledged',true,'risk_acknowledged',true,'health_consent',true,'safety_reviewed',true));
 if not exists(select 1 from jsonb_array_elements(public.ls_booking_clients()) x where x->>'id'='44000000-0000-4000-8000-000000000009') then raise exception 'Offline consent not eligible';end if;
 perform public.ls_admin_offline_intake('44000000-0000-4000-8000-000000000009','withdraw');
 if exists(select 1 from jsonb_array_elements(public.ls_booking_clients()) x where x->>'id'='44000000-0000-4000-8000-000000000009') then raise exception 'Offline withdrawal ignored';end if;

 price:=(public.ls_admin_booking_detail(b)->'booking'->>'price_cents')::int;
 perform public.ls_admin_adjust_price(b,price,price-100,'QA explicit discount',gen_random_uuid());
 if (public.ls_admin_booking_detail(b)->'booking'->>'negotiated_cents')::int<>price-100 or jsonb_array_length(public.ls_admin_price_history(b))<>1 then raise exception 'Adjustment history missing';end if;
 perform public.ls_admin_payment('booking_receipt',jsonb_build_object('booking_id',b,'agreed_cents',price-100,'amount_cents',1000,'method','pix','verified_payment',true,'request_id',gen_random_uuid()));
 begin perform public.ls_admin_adjust_price(b,price-100,999,'QA invalid discount',gen_random_uuid());raise exception 'Adjustment below receipt' using errcode='XX000';exception when raise_exception then null;end;
 perform public.ls_admin_adjust_price(b,price-100,price-200,'QA after payment',gen_random_uuid());
 perform public.ls_admin_action('booking_status',jsonb_build_object('id',b,'status','cancelled'));
 perform public.ls_admin_booking_refund(b,500,'pix','QA recorded refund',gen_random_uuid(),true);
 begin perform public.ls_admin_booking_refund(b,501,'pix','QA excessive refund',gen_random_uuid(),true);raise exception 'Excess refund' using errcode='XX000';exception when raise_exception then null;end;
 if jsonb_array_length(public.ls_admin_booking_refunds(b))<>1 then raise exception 'Refund history missing';end if;


 perform public.ls_admin_service_media_save('molde-f1','44000000-0000-4000-8000-000000000011','QA approved description');
 if not exists(select 1 from jsonb_array_elements(public.ls_catalog()) x where x->>'id'='molde-f1' and x->>'image_alt'='QA approved description') then raise exception 'Service image not published';end if;
 begin perform public.ls_admin_service_media_save('molde-f1','44000000-0000-4000-8000-000000000012','QA draft');raise exception 'Draft accepted' using errcode='XX000';exception when raise_exception then null;end;
end $$;
reset role;
update public.ls_portfolio set status='archived' where id='44000000-0000-4000-8000-000000000011';
set local role authenticated;
do $$begin
 if exists(select 1 from jsonb_array_elements(public.ls_catalog()) x where x->>'id'='molde-f1' and x ? 'image_url') then raise exception 'Archived media exposed';end if;
 perform public.ls_admin_service_media_save('molde-f1',null,null);
end $$;
reset role;
select set_config('request.jwt.claims','{"aal":"aal1"}',true);
set local role authenticated;
do $$begin begin perform public.ls_admin_service_media_save('molde-f1',null,null);raise exception 'AAL1 service media access allowed';exception when insufficient_privilege then null;end;end $$;
reset role;
select set_config('request.jwt.claims','{"role":"service_role"}',true);
set local role service_role;
do $$begin if jsonb_array_length(public.ls_notification_claim(1))<>0 then raise exception 'Disabled queue claimed';end if;end $$;
reset role;
-- Enable only in rolled-back SQL fixture; no message provider or real recipients.
update ls_private.notification_settings set delivery_enabled=true where id;
set local role service_role;
do $$declare e jsonb; eid uuid; lease uuid; begin
 e:=public.ls_notification_claim(1)->0;
 if e is null then raise exception 'No due event';end if;
 eid:=(e->>'id')::uuid;lease:=(e->>'lease_token')::uuid;
 perform public.ls_notification_settle(eid,lease,'retry','timeout');
 begin perform public.ls_notification_settle(eid,lease,'sent',null);raise exception 'Stale lease accepted' using errcode='XX000';exception when unique_violation then null;end;
 if exists(select 1 from jsonb_array_elements(public.ls_notification_claim(25)) x where x->>'id'=eid::text) then raise exception 'Retry delay ignored';end if;
end $$;
reset role;
select set_config('request.jwt.claim.sub','44000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"aal":"aal2","amr":[{"method":"password"},{"method":"totp"}]}',true);
set local role authenticated;
do $$declare prior jsonb; d jsonb; p jsonb; r jsonb;begin
 prior:=public.ls_content();
 d:=public.ls_admin_cms('save','{"content":{"professional":"QA professional","promotion":"QA only"}}');
 if public.ls_content() is distinct from prior then raise exception 'Draft exposed';end if;
 p:=public.ls_admin_cms('publish',jsonb_build_object('expected_revision',d->>'revision','confirmed',true));
 if public.ls_content()->>'promotion'<>'QA only' then raise exception 'Publication missing';end if;
 r:=public.ls_admin_cms('restore_draft',jsonb_build_object('history_id',p->>'previous_revision'));
 perform public.ls_admin_cms('publish',jsonb_build_object('expected_revision',r->>'revision','confirmed',true));
 if public.ls_content() is distinct from prior then raise exception 'Restoration failed';end if;
end $$;
reset role;
-- Direct service image metadata contract, no storage bytes in SQL fixture.
select set_config('request.jwt.claims','{"role":"service_role"}',true);
set local role service_role;
do $$declare a uuid:='44000000-0000-4000-8000-000000000030'; b uuid:='44000000-0000-4000-8000-000000000031'; actor uuid:='44000000-0000-4000-8000-000000000001'; meta jsonb:='{"service_id":"molde-f1","alt":"QA asset","consent":true}';begin
 perform public.ls_service_media_register(actor,a,'image/jpeg',512,meta,'https://qa.invalid/functions/v1/luence-media?asset='||a);
 if public.ls_media_lookup(a,null,false,false) is distinct from a::text||'/image.jpg' then raise exception 'Direct image unavailable';end if;
 perform public.ls_service_media_register(actor,b,'image/jpeg',512,meta,'https://qa.invalid/functions/v1/luence-media?asset='||b);
 if public.ls_media_lookup(a,null,false,false) is not null then raise exception 'Replaced image exposed';end if;
 end $$;
reset role;
select set_config('request.jwt.claim.sub','44000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"aal":"aal2","amr":[{"method":"password"},{"method":"totp"}]}',true);
set local role authenticated;
select public.ls_admin_service_asset_remove('molde-f1');
reset role;
select set_config('request.jwt.claims','{"role":"service_role"}',true);
set local role service_role;
do $$begin
 if public.ls_media_lookup('44000000-0000-4000-8000-000000000031',null,false,false) is not null then raise exception 'Removed direct image exposed';end if;
end $$;
reset role;
-- Verified email-bound offline linking, with both identities simulated only in fixture.
insert into auth.users(id,email_confirmed_at,raw_user_meta_data,email) values
 ('44000000-0000-4000-8000-000000000020',now(),'{"full_name":"Link QA","phone":"+5561999800020"}','link@qa.invalid');
insert into public.ls_customers(id,full_name,phone) values ('44000000-0000-4000-8000-000000000021','Link QA','+5561999800020');
select set_config('request.jwt.claim.sub','44000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"aal":"aal2","amr":[{"method":"password"},{"method":"totp"}]}',true);
set local role authenticated;
select public.ls_admin_offline_link('44000000-0000-4000-8000-000000000021','issue','link@qa.invalid',true)->>'code' as link_code \gset
select set_config('qa.link_code',:'link_code',true);
select set_config('request.jwt.claim.sub','44000000-0000-4000-8000-000000000002',true);
do $$begin
 begin perform public.ls_offline_link_claim(current_setting('qa.link_code'));raise exception 'Wrong identity linked' using errcode='XX000';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','44000000-0000-4000-8000-000000000020',true);
do $$declare v uuid; begin
 select (public.ls_account_terms()->>'version')::uuid into v;
 if v is not null then perform public.ls_account_terms_accept(v);end if;
 if not (public.ls_offline_link_status()->>'required')::boolean then raise exception 'Missing link gate';end if;
 begin perform public.ls_account();raise exception 'Duplicate allowed' using errcode='XX000';exception when insufficient_privilege then null;end;
 perform public.ls_offline_link_claim(current_setting('qa.link_code'));
 begin perform public.ls_offline_link_claim(current_setting('qa.link_code'));raise exception 'Code replay' using errcode='XX000';exception when insufficient_privilege then null;end;
 if (public.ls_account()->'profile'->>'phone')<>'+5561999800020' then raise exception 'Contact lost';end if;
end $$;
reset role;
do $$begin
 if not exists(select 1 from public.ls_customers where id='44000000-0000-4000-8000-000000000021' and user_id='44000000-0000-4000-8000-000000000020') then raise exception 'Original customer not retained';end if;
end $$;

-- Notification recipient selection: only synthetic local fixture; no actual message is sent.
update auth.users set email='admin-fixture@qa.invalid' where id='44000000-0000-4000-8000-000000000001';
update ls_private.notification_settings set delivery_enabled=true,delivery_started_at=now()-interval '1 day',administrative_recipient='44000000-0000-4000-8000-000000000001' where id;
update ls_private.booking_outbox set lease_token='44000000-0000-4000-8000-000000000040',lease_until=now()+interval '2 minutes',state='awaiting_provider'
 where id=(select e.id from ls_private.booking_outbox e join public.ls_bookings b on b.id=e.booking_id where e.kind='admin_new' and b.status in('pending','confirmed') limit 1);
select id as notification_id from ls_private.booking_outbox where lease_token='44000000-0000-4000-8000-000000000040' \gset
select set_config('qa.notification_id',:'notification_id',true);
select set_config('request.jwt.claims','{"role":"service_role"}',true);
set local role service_role;
do $$declare p jsonb; q jsonb; begin
 p:=public.ls_notification_context(current_setting('qa.notification_id')::uuid,'44000000-0000-4000-8000-000000000040');
 if p->>'recipient' is distinct from 'admin-fixture@qa.invalid' or not (p->>'eligible')::boolean then raise exception 'Verified recipient not selected';end if;
 q:=public.ls_notification_context(current_setting('qa.notification_id')::uuid,'44000000-0000-4000-8000-000000000040');
 if q is distinct from p then raise exception 'Retry payload changed';end if;
end $$;
reset role;
update ls_private.notification_settings set delivery_enabled=false where id;
set local role service_role;
do $$begin
 if (public.ls_notification_context(current_setting('qa.notification_id')::uuid,'44000000-0000-4000-8000-000000000040')->>'eligible')::boolean then raise exception 'Disabled delivery allowed';end if;
end $$;
reset role;
rollback;
\echo PHASE04 SQL FIXTURE PASS (not actual provider or hosted verification)
