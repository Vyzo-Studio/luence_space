begin;
do $test$
declare d date:=date '2099-12-28';s text;
begin
 -- V12: interval bounds must be exercised on a regular working day.
 if not public.luence_is_open_day(d) then d:=d+1;end if;
 if not public.luence_is_open_day(d) then raise exception 'QA regular day not found';end if;
 select id into s from public.luence_services where active order by id limit 1;
 if s is null then raise exception 'QA needs a service';end if;
 if exists(select 1 from public.luence_bookings where booking_date=d) or exists(select 1 from public.luence_blocked_slots where booking_date=d) then raise exception 'QA date occupied';end if;
 if not public.luence_interval_has_conflict(d,time '23:30',60) or not public.luence_interval_has_conflict(d,time '17:30',60) or not public.luence_interval_has_conflict(d,time '08:15',30) or public.luence_interval_has_conflict(d,time '17:30',30) then raise exception 'QA invalid bounds';end if;
 insert into public.luence_bookings(customer_name,customer_phone,service_id,service_name,service_amount_cents,duration_minutes,booking_date,booking_time,status,payment_status,completed_at)
 values('QA interval only','00000000000',s,'QA synthetic',0,60,d,time '10:00','completed','unpaid',now());
 if not public.luence_interval_has_conflict(d,time '10:30',30) or not public.luence_interval_has_conflict(d,time '09:30',60) or public.luence_interval_has_conflict(d,time '09:30',30) or public.luence_interval_has_conflict(d,time '11:00',30) then raise exception 'QA completed overlap failed';end if;
 insert into public.luence_bookings(customer_name,customer_phone,service_id,service_name,service_amount_cents,duration_minutes,booking_date,booking_time,status,payment_status,expires_at)
 values('QA interval only','00000000000',s,'QA synthetic',0,30,d,time '12:00','pending','unpaid',now()-interval '1 minute'),('QA interval only','00000000000',s,'QA synthetic',0,30,d,time '13:00','pending','unpaid',now()+interval '5 minutes');
 if public.luence_interval_has_conflict(d,time '12:00',30) or not public.luence_interval_has_conflict(d,time '13:00',30) then raise exception 'QA hold expiry failed';end if;
end;$test$;
select 'interval regression checks passed' as result;
rollback;
