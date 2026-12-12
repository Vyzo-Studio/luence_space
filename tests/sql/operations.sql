\set ON_ERROR_STOP on
begin;
insert into auth.users values('10000000-0000-4000-8000-000000000001',now(),'{"full_name":"QA Admin","phone":"+5561999990001"}'),('10000000-0000-4000-8000-000000000002',now(),'{"full_name":"QA A","phone":"+5561999990002"}'),('10000000-0000-4000-8000-000000000003',now(),'{"full_name":"QA B","phone":"+5561999990003"}');
insert into public.luence_admin_users values('10000000-0000-4000-8000-000000000001');
update public.ls_release_flags set account_enabled=true,admin_enabled=true,booking_enabled=true,commercial_enabled=true,stock_enabled=true where id;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"aal":"aal2"}',true);
set local role authenticated;
do $$declare m uuid;s uuid;r jsonb;dd date:=(now() at time zone 'America/Sao_Paulo')::date;begin
 if (public.ls_operational_status()->>'booking_ready')::boolean then raise exception 'Unsafe initial schedule';end if;
 if public.ls_public_business()<>'{}'::jsonb then raise exception 'Unconfirmed public data';end if;
 perform public.ls_admin_setup('{"controller":"QA controller","legal_email":"qa@example.invalid","whatsapp":"+5561999990001","instagram":"qa_only","retention":"QA retention test","confirmed":true}');
 if public.ls_public_business()->>'controller'<>'QA controller' then raise exception 'Business settings not persisted';end if;
 begin perform public.ls_schedule_control(true);raise exception 'Invalid schedule accepted';exception when raise_exception then if sqlerrm='Invalid schedule accepted' then raise;end if;end;
 perform public.ls_admin_action('schedule',jsonb_build_object('anchor',dd+1,'start_time','08:00','end_time','18:00','step',30,'horizon',30,'hold',5,'verified','on'));
 perform public.ls_schedule_control(true);
 if not (public.ls_operational_status()->>'booking_ready')::boolean then raise exception 'Schedule not opened';end if;
 perform public.ls_schedule_control(false);
 m:=(public.ls_admin_action('material','{"name":"QA gel","unit":"un","minimum":1}')->>'id')::uuid;
 s:=(public.ls_admin_ops('supplier','{"name":"QA fornecedor"}')->>'id')::uuid;
 r:=jsonb_build_object('supplier_id',s,'material_id',m,'quantity',3,'amount_cents',1234,'method','pix','request_id','20000000-0000-4000-8000-000000000001');
 perform public.ls_admin_ops('purchase',r);perform public.ls_admin_ops('purchase',r);
 if (public.ls_reports(dd,dd)->>'expenses')::bigint<>1234 then raise exception 'Duplicate expense';end if;
 if (public.ls_admin_read('materiais')->'materials'->0->>'quantity')::numeric<>3 then raise exception 'Duplicate or missing stock';end if;
 perform public.ls_admin_ops('template',jsonb_build_object('title','QA modelo','lines',jsonb_build_array(jsonb_build_object('serviceId','molde-f1','quantity',2,'unit',7000,'catalogUnit',8500)),'package_discount',1000));
 if jsonb_array_length(public.ls_admin_ops('list')->'templates')<>1 then raise exception 'Template missing';end if;
end$$;
reset role;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',true);
select set_config('request.jwt.claims','{"aal":"aal1"}',true);
set local role authenticated;
select public.ls_customer_options('save','{"shape":"oval","finish":"brilho","reminders":false}');
select public.ls_customer_options('privacy','{"kind":"correction","detail":"QA"}');
do $$begin
 if public.ls_customer_options('read')->'preferences'->>'shape'<>'oval' then raise exception 'Preference not saved';end if;
 begin perform public.ls_admin_ops('list');raise exception 'Unauthorized admin';exception when insufficient_privilege then null;end;
 begin perform public.ls_admin_setup();raise exception 'Unauthorized setup';exception when insufficient_privilege then null;end;
end$$;
reset role;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000003',true);
set local role authenticated;
do $$begin if jsonb_array_length(public.ls_customer_options('read')->'requests')<>0 then raise exception 'Privacy request leaked';end if;end$$;
reset role;
rollback;
\echo Operations SQL acceptance passed
