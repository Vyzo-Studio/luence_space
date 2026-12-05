#!/usr/bin/env bash
set -euo pipefail
test -n "$PG_CONTAINER"
db(){ docker exec -i "$PG_CONTAINER" psql -X -v ON_ERROR_STOP=1 -U postgres -d luence_qa "$@"; }
u=$(db -Atc 'select gen_random_uuid()')
a=$(db -Atc 'select gen_random_uuid()')
day=$(db -Atc "select d::date from generate_series((timezone('America/Sao_Paulo',now())::date+2)::timestamp,(timezone('America/Sao_Paulo',now())::date+10)::timestamp,interval '1 day') d where public.luence_is_open_day(d::date) limit 1")
[[ "$day" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]
contract=$(db -At <<SQL
INSERT INTO auth.users(id,email,email_confirmed_at) VALUES('$u','$u@v14-race.invalid',now()),('$a','$a@v14-race.invalid',now());
INSERT INTO public.luence_admin_users(user_id) VALUES('$a');
SELECT set_config('request.jwt.claim.sub','$u',false);
SELECT public.luence_membership_register_profile('Synthetic V14 final credit','61999990044') AS cid \gset
SELECT set_config('request.jwt.claim.sub','$a',false);
SELECT public.luence_membership_admin_save_plan(null,'Synthetic final credit plan','',5000,30,'[{"service_id":"qa-service-b","quantity":1}]'::jsonb,false,true) AS pid \gset
SELECT public.luence_membership_admin_assign(gen_random_uuid(),:'cid',:'pid',timezone('America/Sao_Paulo',now())::date) AS mid \gset
SELECT public.luence_membership_admin_pay(gen_random_uuid(),:'mid',5000,'pix',timezone('America/Sao_Paulo',now())::date);
SELECT :'mid';
SQL
)
contract=$(printf '%s\n' "$contract"|tail -1)
[[ "$contract" =~ ^[0-9a-f-]{36}$ ]]
logs=$(mktemp -d);trap 'rm -rf "$logs"' EXIT
set +e
db -c "BEGIN; SET LOCAL ROLE authenticated; SELECT set_config('request.jwt.claim.sub','$u',true); SELECT public.luence_membership_book(gen_random_uuid(),'$contract','qa-service-b',date '$day',time '12:00'); SELECT pg_sleep(1); COMMIT;" > "$logs/credit1" 2>&1 & x=$!
sleep 0.15
db -c "BEGIN; SET LOCAL ROLE authenticated; SELECT set_config('request.jwt.claim.sub','$u',true); SELECT public.luence_membership_book(gen_random_uuid(),'$contract','qa-service-b',date '$day',time '13:00'); COMMIT;" > "$logs/credit2" 2>&1 & y=$!
wait "$x";rx=$?;wait "$y";ry=$?
set -e
test "$(( (rx==0)+(ry==0) ))" -eq 1
test "$(db -Atc "select luence_membership_private.balance('$contract','qa-service-b')")" = 0
test "$(db -Atc "select luence_membership_private.reserved('$contract','qa-service-b')")" = 1
echo 'PASS PLAN-03 two independent connections competing for one final credit, zero negative balance'
booking=$(db -At <<SQL
INSERT INTO public.luence_bookings(customer_name,customer_phone,service_id,service_name,service_amount_cents,duration_minutes,booking_date,booking_time,status,payment_status) VALUES('Synthetic V14 concurrent receipt','61999990045','qa-service-b','Synthetic QA B',5000,30,timezone('America/Sao_Paulo',now())::date,time '14:00','confirmed','unpaid') RETURNING id;
SQL
)
booking=$(printf '%s\n' "$booking"|head -1)
[[ "$booking" =~ ^[0-9a-f-]{36}$ ]]
set +e
db -c "BEGIN; SET LOCAL ROLE authenticated; SELECT set_config('request.jwt.claim.sub','$a',true); SELECT public.luence_admin3_checkout(gen_random_uuid(),'$booking','[{\"method\":\"pix\",\"amount_cents\":5000}]',0,timezone('America/Sao_Paulo',now())::date,'Synthetic concurrent receipt'); SELECT pg_sleep(1); COMMIT;" > "$logs/receipt1" 2>&1 & x=$!
sleep 0.15
db -c "BEGIN; SET LOCAL ROLE authenticated; SELECT set_config('request.jwt.claim.sub','$a',true); SELECT public.luence_admin3_checkout(gen_random_uuid(),'$booking','[{\"method\":\"pix\",\"amount_cents\":5000}]',0,timezone('America/Sao_Paulo',now())::date,'Synthetic concurrent receipt'); COMMIT;" > "$logs/receipt2" 2>&1 & y=$!
wait "$x";rx=$?;wait "$y";ry=$?
set -e
test "$(( (rx==0)+(ry==0) ))" -ge 1
test "$(db -Atc "select count(*) from luence_admin_private.receipts where target_id='$booking'")" = 1
test "$(db -Atc "select coalesce(sum(amount_cents),0) from luence_admin_private.receipts where target_id='$booking'")" = 5000
test "$(db -Atc "select status from public.luence_bookings where id='$booking'")" = completed
echo 'PASS FIN-05 concurrent checkout, one receipt of exact amount and one completed booking'
