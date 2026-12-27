"""Phase 04 actual provider regression. The imported harness rejects every non-local endpoint."""
from pathlib import Path
exec(Path('tests/phase02-provider.py').read_text().split('# Phase 02:')[0],globals())
a,_=signup("phase04-a@qa.invalid","QA Phase Four A","+5561999800001")
b,_=signup("phase04-b@qa.invalid","QA Phase Four B","+5561999800002")
admin,_=signup("phase04-admin@qa.invalid","QA Phase Four Admin","+5561999800003")
ta,tb=a["access_token"],b["access_token"]
t1=auth("token?grant_type=password",dict(email="phase04-admin@qa.invalid",password="QaStrong!2026"))["access_token"]
sql("insert into public.luence_admin_users(user_id) values ('"+str(uuid.UUID(admin["user"]["id"]))+"')")
sql("update public.ls_release_flags set account_enabled=true,admin_enabled=true,booking_enabled=true,commercial_enabled=true,media_enabled=true,stock_enabled=true where id")
factor=auth("factors",dict(factor_type="totp",friendly_name="Phase04 QA"),t1)
challenge=auth("factors/"+factor["id"]+"/challenge",{},t1)
session=auth("factors/"+factor["id"]+"/verify",dict(challenge_id=challenge["id"],code=totp(factor["totp"]["secret"])),t1)
t2=session["access_token"]
assert rpc("ls_admin_access",token=t2)["allowed"]
def core(action,payload,token=t2,ok=True): return rpc("ls_admin_core",dict(p_action=action,p_payload=payload),token,ok)
def admin_slots(day,service="molde-f1",booking=None): return [x["start_time"] for x in rpc("ls_admin_slots",dict(p_day=day,p_service=service,p_booking=booking),t2)]
def public_slots(day,service="molde-f1"): return [x["start_time"] for x in rpc("ls_slots",dict(p_service=service,p_day=day))]
def cal(day,token=t2): return rpc("ls_admin_calendar",dict(p_from=day,p_to=day,p_service="molde-f1"),token)
def detail(id):return rpc("ls_admin_booking_detail",dict(p_id=id),t2)
today=datetime.datetime.now(ZoneInfo("America/Sao_Paulo")).date()
def parity(d): return d.day%2==((d.year-2026)*12+d.month-12)%2
day=next(today+datetime.timedelta(days=i) for i in range(1,12) if parity(today+datetime.timedelta(days=i))).isoformat()
other=next(today+datetime.timedelta(days=i) for i in range(1,12) if not parity(today+datetime.timedelta(days=i))).isoformat()
for token in (None,ta,t1):
    rpc("ls_admin_calendar",dict(p_from=day,p_to=day,p_service="molde-f1"),token,False)
    rpc("ls_admin_services",token=token,ok=False)
    rpc("ls_admin_customers",dict(p_search="",p_page=0,p_size=25),token,False)
    core("customer_save",dict(full_name="Unauthorized QA",phone="+5561999800099"),token,False)
print("PHASE04 AUTHORIZATION PASS anon/customer/AAL1 denied",flush=True)
rpc("ls_account",token=ta);rpc("ls_account",token=tb)
customers=rpc("ls_admin_customers",dict(p_search="Phase Four",p_page=0,p_size=1),t2)
assert customers["total"]==2 and len(customers["rows"])==1
customers=rpc("ls_admin_customers",dict(p_search="Phase Four",p_page=0,p_size=25),t2)["rows"]
ca=next(c["id"] for c in customers if c["full_name"].endswith(" A"))
cb=next(c["id"] for c in customers if c["full_name"].endswith(" B"))
payload=dict(customer_id=ca,service_id="molde-f1",day=day,start_time="08:00",request_id=rid(),intake_reconfirmed=True)
core("manual_booking",payload,ok=False)
assert not rpc("ls_operational_status")["booking_ready"]
assert admin_slots(day)[-1]=="16:00" and public_slots(day)==[]
assert cal(day)["days"][0]["state"]=="available" and cal(other)["days"][0]["state"]=="closed"
def rule(action,payload,token=t2,ok=True):return rpc("ls_admin_rule_action",dict(p_action=action,p_payload=payload),token,ok)
all_days=list(range(7))
rule("schedule_rules",dict(weekdays=all_days,monthly_parity_enabled=True,min_advance_minutes=10080,confirmed=True))
assert not admin_slots(day)
rule("schedule_rules",dict(weekdays=all_days,monthly_parity_enabled=True,min_advance_minutes=0,confirmed=True))
br=rule("break_save",dict(weekdays=all_days,start_time="08:00",end_time="10:30",first_day=day,last_day=day,reason="QA"))
assert "08:00" not in admin_slots(day)
rule("break_remove",dict(id=br["id"]))
rule("service_rule_save",dict(service_id="molde-f1",weekdays=all_days,start_time="10:00",end_time="18:30"))
assert admin_slots(day)[0]=="10:00"
rule("service_rule_remove",dict(service_id="molde-f1"))
assert admin_slots(day)[0]=="08:00"
print("PHASE04 shared scheduling rules, minimum lead, recurring break, service restriction PASS",flush=True)

rpc("ls_admin_setup",dict(p_payload=dict(controller="QA synthetic controller",legal_email="qa@qa.invalid",retention="Synthetic QA only.",confirmed=True)),t2)
rpc("ls_intake_admin",dict(p_action="configure",p_payload=dict(legal_review=True,terms="Synthetic test terms only, never production text.",privacy_notice="Synthetic test privacy only, never production text.")),t2)
for token,last,phone in [(ta,"A","+5561999800001"),(tb,"B","+5561999800002")]:
    version=rpc("ls_intake",dict(p_action="read"),token)["version"]
    assert rpc("ls_intake",dict(p_action="save",p_payload=dict(version=version,first_name="QA",last_name=last,phone=phone,answer="no",terms=True,privacy=True,risk=True,adult=True,health_consent=True)),token)["ready"]
first=core("manual_booking",payload)
assert core("manual_booking",payload)["id"]==first["id"]
assert first["id"] in [k["id"] for k in cal(day)["days"][0]["bookings"]]
rule("break_save",dict(weekdays=all_days,start_time="08:00",end_time="09:00",first_day=day,last_day=day,reason="Conflict"),ok=False)
assert not rpc("ls_admin_rules",token=t2)["breaks"]
assert not public_slots(day)
rpc("ls_schedule_control",dict(p_ready=True),t2)
assert "08:00" not in public_slots(day)
second=core("manual_booking",dict(customer_id=cb,service_id="molde-f1",day=day,start_time="11:00",request_id=rid(),intake_reconfirmed=True))
old=detail(first["id"])["booking"]
move=dict(id=first["id"],day=day,start_time="11:30",expected_day=day,expected_start="08:00",request_id=rid(),intake_reconfirmed=True)
core("reschedule",move,ok=False)
assert detail(first["id"])["booking"]["start_time"]==old["start_time"]
# Change catalogue while keeping historical booking snapshots intact.
s=next(x for x in rpc("ls_admin_services",token=t2) if x["id"]=="molde-f1")
update=dict(id=s["id"],name=s["name"],price_cents=9000,regular_price_cents=10000,duration_minutes=120,description=s["description"],sort_order=s["sort_order"],inclusions=s["inclusions"],promotional=True,active=True,archive=False)
core("service_save",update)
assert next(x for x in rpc("ls_catalog") if x["id"]=="molde-f1")["price_cents"]==9000
assert detail(first["id"])["booking"]["duration_minutes"]==150
move.update(start_time="14:00",request_id=rid())
assert core("reschedule",move)["id"]==first["id"]
assert core("reschedule",move)["id"]==first["id"]
moved=detail(first["id"])
assert moved["booking"]["start_time"]=="14:00:00" and moved["booking"]["end_time"]=="16:30:00"
assert moved["booking"]["price_cents"]==8500 and len(moved["changes"])==1
assert "08:00" in public_slots(day) and "14:00" not in public_slots(day)
assert next(k for k in rpc("ls_account",token=ta)["bookings"] if k["id"]==first["id"])["start_time"]=="14:00:00"
assert all(k["id"]!=first["id"] for k in rpc("ls_account",token=tb)["bookings"])
print("PHASE04 atomic reschedule, retained snapshots, idempotency, availability and customer sync PASS",flush=True)
# Competing move and real customer hold: exactly one can take overlapping intervals.
move2=dict(id=first["id"],day=day,start_time="08:00",expected_day=day,expected_start="14:00",request_id=rid(),intake_reconfirmed=True)
def compete(which):
 try:
    if which==0:return core("reschedule",move2)
    return rpc("ls_hold",dict(p_payload=dict(service_id="molde-f1",day=day,start_time="08:30",request_id=rid(),intake_reconfirmed=True)),tb)
 except AssertionError:return None
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool: results=list(pool.map(compete,[0,1]))
assert len([r for r in results if r])==1
if results[1]: rpc("ls_release_hold",dict(p_id=results[1]["id"]),tb)
core("staff_note",dict(id=first["id"],note="Private synthetic operational note"))
assert detail(first["id"])["staff_note"]=="Private synthetic operational note"
assert "Private synthetic operational note" not in json.dumps(rpc("ls_account",token=ta))
rpc("ls_admin_booking_detail",dict(p_id=first["id"]),ta,False)
# Edit exception atomically; conflicting new window rolls back.
e=act("exception",dict(day=day,kind="block",start_time="17:00",end_time="18:00",reason="QA"),t2)
core("edit_exception",dict(id=e["id"],day=day,kind="block",start_time="11:00",end_time="12:00",reason="Conflict"),ok=False)
assert next(k for k in cal(day)["days"][0]["exceptions"] if k["id"]==e["id"])["start_time"]=="17:00:00"
core("edit_exception",dict(id=e["id"],day=day,kind="block",start_time="17:30",end_time="18:00",reason="Edited"))
assert next(k for k in cal(day)["days"][0]["exceptions"] if k["id"]==e["id"])["start_time"]=="17:30:00"
assert core("customer_save",dict(id=ca,full_name="QA Phase Four A edited",phone="+5561999800001",preferences="QA"))["id"]==ca
assert rpc("ls_admin_customer_detail",dict(p_id=ca),t2)["customer"]["linked"]
core("customer_save",dict(full_name="Duplicate QA",phone="+5561999800001"),ok=False)
offline=core("customer_save",dict(full_name="Offline QA",phone="+5561999800004"))
core("manual_booking",dict(customer_id=offline["id"],service_id="molde-f1",day=day,start_time="16:00",request_id=rid(),intake_reconfirmed=True),ok=False)
new=core("service_save",dict(name="Test service",description="Synthetic",price_cents=3000,regular_price_cents=None,duration_minutes=45,sort_order=100,inclusions=[],promotional=False,active=True,archive=False))
assert new["id"] in [x["id"] for x in rpc("ls_catalog")]
core("service_save",dict(id=new["id"],name="Test service",description="Synthetic",price_cents=3000,duration_minutes=45,sort_order=100,inclusions=[],promotional=False,active=False,archive=True))
assert new["id"] not in [x["id"] for x in rpc("ls_catalog")]
print("PHASE04 service CRUD, exception rollback, private notes, CRM and offline safety PASS",flush=True)
offline_pol=rpc("ls_admin_offline_intake",dict(p_customer=offline["id"],p_action="read"),t2)
offline_payload=dict(p_customer=offline["id"],p_action="record",p_payload=dict(version=offline_pol["version"],receipt_reference="QA-ONLY-001",identity_verified=True,age_confirmed=True,terms_acknowledged=True,privacy_acknowledged=True,risk_acknowledged=True,health_consent=True,safety_reviewed=True))
rpc("ls_admin_offline_intake",offline_payload,ta,False)
rpc("ls_admin_offline_intake",dict(offline_payload,p_payload=dict(offline_payload["p_payload"],health_consent=False)),t2,False)
rpc("ls_admin_offline_intake",offline_payload,t2)
assert any(c["id"]==offline["id"] for c in rpc("ls_booking_clients",token=t2))
offday=next(today+datetime.timedelta(days=i) for i in range(22,29) if parity(today+datetime.timedelta(days=i))).isoformat()
offbook=core("manual_booking",dict(customer_id=offline["id"],service_id="molde-f1",day=offday,start_time="08:00",request_id=rid(),intake_reconfirmed=True))
assert detail(offbook["id"])["booking"]["customer_id"]==offline["id"]
act("booking_status",dict(id=offbook["id"],status="cancelled"),t2)
rpc("ls_admin_offline_intake",dict(p_customer=offline["id"],p_action="withdraw"),t2)
assert all(c["id"]!=offline["id"] for c in rpc("ls_booking_clients",token=t2))
core("manual_booking",dict(customer_id=offline["id"],service_id="molde-f1",day=offday,start_time="08:00",request_id=rid(),intake_reconfirmed=True),ok=False)
print("PHASE042 documented offline consent, manual booking, withdrawal and authorization PASS",flush=True)

# Controlled fixture past appointment: no actual waiting or hosted write.
sql("update public.ls_bookings set day=ls_private.local_day()-1 where id='"+str(uuid.UUID(second["id"]))+"'")
core("no_show",dict(id=second["id"],request_id=rid()))
assert detail(second["id"])["booking"]["status"]=="no_show"
assert next(k for k in rpc("ls_account",token=tb)["bookings"] if k["id"]==second["id"])["status"]=="no_show"
overview=rpc("ls_admin_overview",token=t2)
assert overview["customer_count"]==3 and overview["received_today"]==0
print("PHASE04 no-show and dashboard actual database aggregates PASS",flush=True)
def payment(action,payload,token=t2,ok=True):return rpc("ls_admin_payment",dict(p_action=action,p_payload=payload),token,ok)
pay=dict(booking_id=first["id"],agreed_cents=8500,amount_cents=1000,method="credit_card",verified_payment=True,request_id=rid())
payment("booking_receipt",pay,ta,False)
r1=payment("booking_receipt",pay)
assert payment("booking_receipt",pay)["id"]==r1["id"]
payment("booking_receipt",dict(pay,method="debit_card",amount_cents=2000,request_id=rid()))
payment("booking_receipt",dict(pay,amount_cents=9000,request_id=rid()),ok=False)
legacy=dict(pay,method="card",amount_cents=500,request_id=rid())
act("booking_receipt",legacy,t2)
payment("booking_receipt",dict(legacy,method="credit_card"),ok=False)
payment("expense",dict(description="Synthetic QA expense",amount_cents=500,method="debit_card",request_id=rid()))
finance=rpc("ls_admin_financial_summary",dict(p_from=today.isoformat(),p_to=today.isoformat()),t2)
assert finance["receipts"]==3500 and finance["expenses"]==500 and finance["net_cents"]==3000
assert {m["method"]:m["cents"] for m in finance["methods"]}=={"credit_card":1000,"debit_card":2000,"card":500}
assert finance["service_receipts"][0]["received_cents"]==3500
assert [r["method"] for r in detail(first["id"])["receipts"]].count("card")==1
print("PHASE04 financial actual centavos, legacy method preservation, independent credit/debit and duplicate rejection PASS",flush=True)
outbox=rpc("ls_admin_outbox",token=t2)
assert not outbox["delivery_enabled"] and any(e["kind"]=="reschedule" for e in outbox["events"])
assert any(e["kind"]=="confirmation" and e["state"]=="obsolete" for e in outbox["events"])
rpc("ls_customer_options",dict(p_action="save",p_payload=dict(reminders=True)),ta)
rpc("ls_admin_outbox_config",dict(p_lead_minutes=60),t2)
assert any(e["kind"]=="reminder" and e["state"]=="awaiting_provider" for e in rpc("ls_admin_outbox",token=t2)["events"])
rpc("ls_customer_options",dict(p_action="save",p_payload=dict(reminders=False)),ta)
assert not any(e["kind"]=="reminder" and e["state"]=="awaiting_provider" for e in rpc("ls_admin_outbox",token=t2)["events"])

rpc("ls_admin_outbox",token=ta,ok=False)
assert any(n["title"]=="Atendimento remarcado" for n in rpc("ls_customer_options",dict(p_action="read"),ta)["notices"])
assert not rpc("ls_account_terms")["configured"]
version=rpc("ls_admin_account_terms",dict(p_terms="Synthetic ordinary terms for isolated QA only.",p_privacy="Synthetic privacy notice for isolated QA only.",p_confirmed=True),t2)["version"]
rpc("ls_account",token=ta,ok=False)
rpc("ls_account_terms_accept",dict(p_version=version),ta)
assert rpc("ls_account_terms",token=ta)["accepted"] and not rpc("ls_account_terms",token=tb)["accepted"]
rpc("ls_account_terms_accept",dict(p_version=version),tb)
assert rpc("ls_admin_customers_filtered",dict(p_filter="offline"),t2)["total"]==1
assert rpc("ls_admin_customers_filtered",dict(p_filter="no_show"),t2)["total"]==1
rpc("ls_admin_customer_note",dict(p_customer=ca,p_note="private CRM QA note"),t2)
assert rpc("ls_admin_customer_detail",dict(p_id=ca),t2)["staff_note"]=="private CRM QA note"
assert "private CRM QA note" not in json.dumps(rpc("ls_account",token=ta))
rpc("ls_admin_customer_note",dict(p_customer=ca,p_note="unauthorized"),ta,False)
rpc("ls_admin_customers_filtered",dict(p_filter="all"),ta,False)

assert rpc("ls_account",token=ta)["profile"]["full_name"]
print("PHASE04 ordinary terms versioned acceptance, scope and internal notices/outbox PASS",flush=True)


# Institutional drafts never leak before explicit publication and restore preserves published state.
site_before=rpc("ls_content")
site_content=dict(about="QA institutional",professional="QA professional",faq="QA FAQ",contact="QA contact",promotion="QA promotion")
cms_args=dict(p_action="save",p_payload=dict(content=site_content))
rpc("ls_admin_cms",cms_args,ta,False)
cms=rpc("ls_admin_cms",cms_args,t2)
assert rpc("ls_content")==site_before
rpc("ls_admin_cms",dict(p_action="publish",p_payload=dict(expected_revision=cms["revision"],confirmed=False)),t2,False)
pub=rpc("ls_admin_cms",dict(p_action="publish",p_payload=dict(expected_revision=cms["revision"],confirmed=True)),t2)
assert rpc("ls_content")["promotion"]=="QA promotion"
restore=rpc("ls_admin_cms",dict(p_action="restore_draft",p_payload=dict(history_id=pub["previous_revision"])),t2)
assert rpc("ls_content")["promotion"]=="QA promotion"
rpc("ls_admin_cms",dict(p_action="publish",p_payload=dict(expected_revision=restore["revision"],confirmed=True)),t2)
assert rpc("ls_content")==site_before
print("PHASE043 CMS draft isolation, explicit publication, revision restoration and AAL2 PASS",flush=True)
# Only published assets are eligible; draft/archive references never leak.
media_look=rid();draft_look=rid()
sql("insert into public.ls_portfolio(id,title,alt,image_url,status) values ('"+media_look+"','QA service photo','QA photo','https://vyzo-studio.github.io/luence_space/assets/look-01.webp','published'),('"+draft_look+"','QA draft photo','QA draft','https://vyzo-studio.github.io/luence_space/assets/look-02.webp','draft')")
media_args=dict(p_service="molde-f1",p_look=media_look,p_alt="QA service image")
rpc("ls_admin_service_media_save",media_args,ta,False)
rpc("ls_admin_service_media_save",media_args,t1,False)
rpc("ls_admin_service_media_save",dict(media_args,p_look=draft_look),t2,False)
rpc("ls_admin_service_media_save",media_args,t2)
assert next(s for s in rpc("ls_catalog") if s["id"]=="molde-f1")["image_alt"]=="QA service image"
sql("update public.ls_portfolio set status='archived' where id='"+media_look+"'")
assert "image_url" not in next(s for s in rpc("ls_catalog") if s["id"]=="molde-f1")
rpc("ls_admin_service_media_save",dict(p_service="molde-f1",p_look=None,p_alt=None),t2)
print("PHASE042 service media published-only, archive and AAL2 permissions PASS",flush=True)
# Service-role contract only: no pretend upload or image bytes at this stage.
service_token=STATUS["SERVICE_ROLE_KEY"]
def direct_asset():
 asset=rid()
 payload=dict(p_actor=admin["user"]["id"],p_id=asset,p_original_mime="image/jpeg",p_original_size=512,p_meta=dict(service_id="molde-f1",alt="QA direct service photo",consent=True),p_public_url=URL+"/functions/v1/luence-media?asset="+asset)
 rpc("ls_service_media_register",payload,t2,False)
 rpc("ls_service_media_register",dict(payload,p_actor=a["user"]["id"]),service_token,False)
 assert rpc("ls_service_media_register",payload,service_token)["ok"]
 return asset
def lookup(asset):return rpc("ls_media_lookup",dict(p_id=asset,p_actor=None,p_admin=False,p_thumb=False),service_token)
asset1=direct_asset();assert lookup(asset1)==asset1+"/image.jpg"
asset2=direct_asset();assert not lookup(asset1) and lookup(asset2)==asset2+"/image.jpg"
rpc("ls_admin_service_asset_remove",dict(p_service="molde-f1"),ta,False)
rpc("ls_admin_service_asset_remove",dict(p_service="molde-f1"),t2)
assert not lookup(asset2) and "image_url" not in next(s for s in rpc("ls_catalog") if s["id"]=="molde-f1")
print("PHASE043 direct service media metadata, role gate, replacement and public withdrawal PASS (no storage bytes)",flush=True)

# Synthetic-only extra catalog and actual provider bookings; no production fixtures.
def save_extra(payload,token=t2,ok=True):return rpc("ls_admin_extra_save",dict(p_payload=payload),token,ok)
extra_cfg=dict(name="Synthetic extra A",description="QA only",price_cents=1000,regular_price_cents=1500,duration_minutes=30,primary_ids=["molde-f1"],weekdays=all_days,start_time="08:00",end_time="18:30",active=True,archive=False)
save_extra(extra_cfg,ta,False);save_extra(extra_cfg,t1,False)
ea=save_extra(extra_cfg)["id"];eb=save_extra(dict(extra_cfg,name="Synthetic extra B",price_cents=2000,regular_price_cents=None,duration_minutes=60))["id"]
assert {x["id"] for x in rpc("ls_extras",dict(p_service="molde-f1"))}=={ea,eb}
assert rpc("ls_extras",dict(p_service="blindagem"))==[]
ex_day=next(today+datetime.timedelta(days=i) for i in range(12,20) if parity(today+datetime.timedelta(days=i))).isoformat()
def extra_slots(ids,token=tb,admin=False,booking=None,ok=True):
 return rpc("ls_extra_slots",dict(p_service="molde-f1",p_day=ex_day,p_extra_ids=ids,p_admin=admin,p_booking=booking),token,ok)
assert extra_slots([ea])[-1]["start_time"]=="16:00"
assert extra_slots([ea,eb])[-1]["start_time"]=="15:00"
extra_slots([ea,ea],ok=False);extra_slots([rid()],ok=False);extra_slots([ea],ta,True,ok=False)
eh_payload=dict(service_id="molde-f1",day=ex_day,start_time="08:00",request_id=rid(),intake_reconfirmed=True,extra_ids=[ea,eb])
eh=rpc("ls_hold",dict(p_payload=eh_payload),tb)
assert eh["price_cents"]==12000 and eh["duration_minutes"]==210 and len(eh["extras"])==2
assert rpc("ls_hold",dict(p_payload=eh_payload),tb)["id"]==eh["id"]
rpc("ls_hold",dict(p_payload=dict(eh_payload,extra_ids=[ea])),tb,False)
save_extra(dict(extra_cfg,id=ea,price_cents=1500,regular_price_cents=2000,duration_minutes=45))
save_extra(dict(extra_cfg,id=eb,name="Synthetic extra B archived",price_cents=2000,regular_price_cents=None,duration_minutes=60,active=False,archive=True))
extra_slots([eb],ok=False)
assert rpc("ls_confirm_hold",dict(p_payload=dict(id=eh["id"])),tb)["status"]=="pending"
snap=next(k for k in rpc("ls_account",token=tb)["bookings"] if k["id"]==eh["id"])
assert snap["price_cents"]==12000 and snap["duration_minutes"]==210 and len(snap["extras_snapshot"])==2
assert detail(eh["id"])["booking"]["extras_snapshot"]==snap["extras_snapshot"]
extra_slots([],ta,booking=eh["id"],ok=False)
assert extra_slots([],tb,booking=eh["id"])[0]["start_time"]=="08:00"
account("reschedule",dict(booking_id=eh["id"],service_id="molde-f1",day=ex_day,start_time="09:00",intake_reconfirmed=True),tb)
assert detail(eh["id"])["booking"]["end_time"]=="12:30:00"
account("cancel",dict(booking_id=eh["id"]),tb)
manual=core("manual_booking",dict(customer_id=ca,service_id="molde-f1",day=ex_day,start_time="08:00",request_id=rid(),intake_reconfirmed=True,extra_ids=[ea]))
assert detail(manual["id"])["booking"]["duration_minutes"]==165
core("reschedule",dict(id=manual["id"],day=ex_day,start_time="10:00",expected_day=ex_day,expected_start="08:00",request_id=rid(),intake_reconfirmed=True))
assert detail(manual["id"])["booking"]["price_cents"]==10500
adj=dict(p_booking=manual["id"],p_expected=10500,p_price=9500,p_reason="Synthetic agreed discount",p_request=rid())
rpc("ls_admin_adjust_price",adj,ta,False)
rpc("ls_admin_adjust_price",dict(adj,p_price=12000),t2,False)
ar=rpc("ls_admin_adjust_price",adj,t2)
assert rpc("ls_admin_adjust_price",adj,t2)["id"]==ar["id"]
assert detail(manual["id"])["booking"]["negotiated_cents"]==9500
assert len(rpc("ls_admin_price_history",dict(p_booking=manual["id"]),t2))==1
rpc("ls_admin_adjust_price",dict(adj,p_request=rid(),p_price=9000),t2,False)
assert not detail(manual["id"])["receipts"]
print("PHASE042 explicit appointment price adjustment, immutable audit and no receipt PASS",flush=True)
rpc("ls_admin_payment",dict(p_action="booking_receipt",p_payload=dict(booking_id=manual["id"],agreed_cents=9500,amount_cents=2000,method="pix",verified_payment=True,request_id=rid())),t2)
rpc("ls_admin_adjust_price",dict(adj,p_expected=9500,p_price=1999,p_request=rid()),t2,False)
rpc("ls_admin_adjust_price",dict(adj,p_expected=9500,p_price=9000,p_request=rid()),t2)
assert len(detail(manual["id"])["receipts"])==1
act("booking_status",dict(id=manual["id"],status="cancelled"),t2)
refund=dict(p_booking=manual["id"],p_amount=1500,p_method="pix",p_reason="Synthetic refund recorded",p_request=rid(),p_confirmed=True)
rpc("ls_admin_booking_refund",refund,ta,False)
rpc("ls_admin_booking_refund",dict(refund,p_confirmed=False),t2,False)
r=rpc("ls_admin_booking_refund",refund,t2)
assert rpc("ls_admin_booking_refund",refund,t2)["id"]==r["id"]
rpc("ls_admin_booking_refund",dict(refund,p_amount=501,p_request=rid()),t2,False)
assert any(x["booking_id"]==manual["id"] and x["amount_cents"]==1500 for x in rpc("ls_customer_booking_refunds",token=ta))
assert not any(x["booking_id"]==manual["id"] for x in rpc("ls_customer_booking_refunds",token=tb))
print("PHASE043 paid adjustment floor, partial refund, idempotency, cancellation and customer isolation PASS",flush=True)
report=rpc("ls_admin_snapshot_reports",dict(p_from=today.isoformat(),p_to=today.isoformat()),t2)
assert any(x["refund_cents"]==1500 and x["service_id"]=="molde-f1" for x in report["booking_refunds_by_service"])
rpc("ls_admin_snapshot_reports",dict(p_from=today.isoformat(),p_to=today.isoformat()),ta,False)


print("PHASE042 extras compatibility, duration, price, immutable hold, archive, owner isolation and reschedule PASS",flush=True)

# Real elapsed appointment hold, not an edited timestamp.
hold_start=public_slots(day)[0]
hold_request=dict(service_id="molde-f1",day=day,start_time=hold_start,request_id=rid(),intake_reconfirmed=True)
hold=rpc("ls_hold",dict(p_payload=hold_request),tb)
assert hold["price_cents"]==9000 and hold["duration_minutes"]==120 and hold["start_time"]==hold_start and hold["end_time"]
assert rpc("ls_hold",dict(p_payload=hold_request),tb)["expires_at"]==hold["expires_at"]
assert rpc("ls_hold",dict(p_payload=hold_request),tb)["id"]==hold["id"]
print("PHASE041 authoritative held snapshot and idempotent expiry PASS",flush=True)
clock=time.monotonic()
assert hold_start not in public_slots(day)
# Actual provider session is kept only in runner memory for authenticated browser tests.
from playwright.sync_api import sync_playwright,expect
import threading
from http.server import SimpleHTTPRequestHandler,ThreadingHTTPServer
class Quiet(SimpleHTTPRequestHandler):
    def log_message(self,*args):pass
server=ThreadingHTTPServer(("127.0.0.1",0),Quiet)
threading.Thread(target=server.serve_forever,daemon=True).start()
base="http://127.0.0.1:"+str(server.server_port)+"/"
origin="https://isolated.supabase.co"
config="export const config="+json.dumps(dict(url=origin,publishableKey="sb_publishable_local_only",accountEnabled=True,signupEnabled=True,recoveryEnabled=True,adminRecoveryEnabled=True,extraServicesEnabled=True,serviceMediaEnabled=True,priceAdjustmentEnabled=True,bookingRefundEnabled=True,offlineIntakeEnabled=True,offlineLinkEnabled=True,writesEnabled=True,adminEnabled=True,publicApiReady=True))
Path("test-results/phase04").mkdir(parents=True,exist_ok=True)
with sync_playwright() as pw:
 provider_http=pw.request.new_context()
 recovery_tokens=[]
 recovery_probe=False
 for name in ["chromium","webkit","firefox"]:
    browser=getattr(pw,name).launch()
    for width in [320,360,390,430,768,1024,1440]:
      for theme in ["light","dark"]:
        page=browser.new_page(viewport={"width":width,"height":900},has_touch=width<=430)
        def intercept(route):
            req=route.request
            if req.url.startswith(base+"src/config.mjs"):
                return route.fulfill(content_type="application/javascript",body=config)
            if req.url.startswith(base):return route.continue_()
            if not req.url.startswith(origin+"/"):return route.abort()
            path=req.url[len(origin):]
            headers={"apikey":KEY,"content-type":"application/json"}
            if "authorization" in req.headers:headers["authorization"]=req.headers["authorization"]
            response=provider_http.fetch(URL+path,method=req.method,data=req.post_data,headers=headers,max_redirects=0)
            try:
                if recovery_probe and path.startswith("/auth/v1/factors/") and path.endswith("/verify") and response.ok:
                    recovery_tokens.append(response.json()["access_token"])
                if path.startswith("/auth/v1/") and response.status>=400:
                    err=response.json()
                    print("Isolated auth HTTP",req.method,path.split("?")[0],response.status,err.get("error_code",err.get("code","unknown")),flush=True)
                return route.fulfill(response=response,headers={"access-control-allow-origin":"*","content-type":"application/json"})
            finally:response.dispose()
        page.route("**/*",intercept)
        payload=dict(access_token=session["access_token"],refresh_token=session["refresh_token"],expires_at=session.get("expires_at",int(time.time())+3600))
        page.add_init_script("localStorage.setItem("+json.dumps("luence.session.v1."+origin)+","+json.dumps(json.dumps(payload))+");localStorage.setItem('luence.theme',"+json.dumps(theme)+")")
        page.goto(base+"admin3.html#hoje")
        expect(page.get_by_role("heading",name="Hoje",exact=True)).to_be_visible(timeout=25000)
        assert page.evaluate("document.documentElement.scrollWidth <= innerWidth+1")
        page.goto(base+"admin3.html#agenda")
        expect(page.get_by_role("heading",name="Atendimentos e disponibilidade")).to_be_visible(timeout=25000)
        if name=="chromium" and width==390 and theme=="light":
            page.get_by_label("Data de referência",exact=True).fill(other)
            expect(page.locator(".phase04-day h3")).to_have_text(datetime.date.fromisoformat(other).strftime("%d/%m/%Y"))
            draft=page.locator("#phase04-manual").get_by_label("Observações (sem dados de saúde)",exact=True)
            draft.fill("Rascunho preservado durante a sincronização")
            extra=act("exception",dict(day=other,kind="open",start_time="08:00",end_time="18:30",reason="QA sync"),t2)
            try:
                expect(page.get_by_text("Agenda atualizada com dados do servidor.",exact=False)).to_be_visible(timeout=45000)
                expect(page.locator(".phase04-day").get_by_text("Abertura extra",exact=False)).to_be_visible()
                expect(draft).to_have_value("Rascunho preservado durante a sincronização")
                print("PHASE041 actual polling updates calendar without clearing manual draft PASS",flush=True)
            finally:
                act("remove_exception",dict(id=extra["id"]),t2)
            week=page.get_by_role("button",name="Semana",exact=True)
            week.focus();expect(week).to_be_focused();page.keyboard.press("Enter")
            expect(page.locator(".phase04-week .phase04-day")).to_have_count(7)
            daily=page.get_by_role("button",name="Dia",exact=True)
            daily.focus();expect(daily).to_be_focused();page.keyboard.press("Enter")
            expect(page.locator(".phase04-day h3")).to_have_count(1)
            print("PHASE043 keyboard calendar mode controls and focus PASS",flush=True)
            page.get_by_role("button",name="Hoje",exact=True).click()
            expect(page.locator(".phase04-day h3")).to_have_text(today.strftime("%d/%m/%Y"))
        if width in [390,1440]:
            page.get_by_label("Data de referência",exact=True).fill(day)
            expect(page.locator(".phase04-day h3")).to_have_text(datetime.date.fromisoformat(day).strftime("%d/%m/%Y"))
            expect(page.locator(".phase04-timeline .phase04-time-column")).to_have_count(1)
            expect(page.locator(".phase04-day").get_by_text("QA A",exact=False)).to_be_visible()
            expect(page.locator(".phase04-timeline .phase04-time-bar.occupied").first).to_be_visible()
            page.screenshot(path=f"test-results/phase04/{name}-{width}-{theme}-day.jpg",full_page=True,type="jpeg")
            assert page.evaluate("document.documentElement.scrollWidth <= innerWidth+1")
            page.get_by_role("button",name="Hoje",exact=True).click()
            expect(page.locator(".phase04-day h3")).to_have_text(today.strftime("%d/%m/%Y"))
        page.get_by_role("button",name="Semana",exact=True).click()
        expect(page.locator(".phase04-week .phase04-day")).to_have_count(7,timeout=25000)
        expect(page.locator(".phase04-timeline .phase04-time-column")).to_have_count(7)
        expected_week=rpc("ls_admin_calendar",dict(p_from=(today-datetime.timedelta(days=today.weekday())).isoformat(),p_to=(today+datetime.timedelta(days=6-today.weekday())).isoformat(),p_service="molde-f1"),t2)["days"]
        assert page.locator(".phase04-time-slot").count() == sum(d["slot_count"] for d in expected_week)
        if width in [390,1440]:page.screenshot(path=f"test-results/phase04/{name}-{width}-{theme}-week.jpg",full_page=True,type="jpeg")
        assert page.evaluate("document.documentElement.scrollWidth <= innerWidth+1")
        page.get_by_role("button",name="Mês",exact=True).click()
        expect(page.locator(".phase04-month")).to_be_visible(timeout=25000)
        assert page.evaluate("document.documentElement.scrollWidth <= innerWidth+1")
        if width in [390,1440]:page.screenshot(path=f"test-results/phase04/{name}-{width}-{theme}-month.jpg",full_page=True,type="jpeg")
        page.goto(base+"admin3.html#servicos")
        expect(page.get_by_role("heading",name="Serviços",exact=True)).to_be_visible(timeout=25000)
        expect(page.get_by_role("heading",name="Criar serviço")).to_be_visible()
        assert page.evaluate("document.documentElement.scrollWidth <= innerWidth+1")
        page.goto(base+"admin3.html#clientes")
        expect(page.get_by_role("heading",name="Clientes",exact=True)).to_be_visible(timeout=25000)
        if width==390 and theme=="light":
            try:
                # Retain the original exact label locator and additionally assert the accessible role/name.
                expect(page.get_by_role("combobox",name="Situação",exact=True)).to_be_visible()
                status_filter=page.get_by_label("Situação",exact=True)
                expect(status_filter).to_have_count(1)
                status_filter.select_option("offline")
                page.get_by_role("button",name="Buscar",exact=True).click()
                expect(page.get_by_text("1 clientes · Página 1")).to_be_visible(timeout=25000)
                expect(page.get_by_label("Situação",exact=True)).to_have_value("offline")
                page.get_by_label("Cadastro desde",exact=True).fill((today-datetime.timedelta(days=1)).isoformat())
                page.get_by_label("Cadastro até",exact=True).fill((today+datetime.timedelta(days=1)).isoformat())
                page.get_by_role("button",name="Buscar",exact=True).click()
                expect(page.get_by_text("1 clientes · Página 1")).to_be_visible(timeout=25000)
                page.get_by_role("button",name="Abrir ficha",exact=True).click()
                expect(page.get_by_role("heading",name="Nota interna da cliente",exact=True)).to_be_visible(timeout=25000)
                note=page.locator("#customer-note").get_by_label("Nota operacional (sem dados de saúde)",exact=True)
                note.fill("CRM isolated browser QA")
                page.locator("#customer-note").get_by_role("button",name="Salvar",exact=True).click()
                expect(page.get_by_text("Nota registrada.",exact=True)).to_be_visible()
                page.screenshot(path=f"test-results/phase04/{name}-{width}-{theme}-crm.jpg",full_page=True,type="jpeg")
            except Exception:
                page.screenshot(path=f"test-results/phase04/{name}-{width}-{theme}-crm-failure.jpg",full_page=True,type="jpeg")
                print("CRM accessibility diagnostic:",page.locator("main").aria_snapshot()[:4000],flush=True)
                raise

        assert page.evaluate("document.documentElement.scrollWidth <= innerWidth+1")
        page.unroute_all(behavior="wait")
        page.close()
        print(f"PHASE04 AUTHENTICATED UI PASS {name} {width} {theme}",flush=True)
    browser.close()
 # Real customer browser state and public polling: retain date, extras and in-progress data.
 browser=pw.chromium.launch()
 page=browser.new_page(viewport={"width":390,"height":900})
 page.route("**/*",intercept)
 customer_payload=dict(access_token=a["access_token"],refresh_token=a["refresh_token"],expires_at=a.get("expires_at",int(time.time())+3600))
 page.add_init_script("localStorage.setItem("+json.dumps("luence.session.v1."+origin)+","+json.dumps(json.dumps(customer_payload))+")")
 page.goto(base+"index.html#agendar")
 expect(page.locator("#booking-service")).to_be_visible(timeout=25000)
 page.locator("#booking-service").select_option("molde-f1")
 expect(page.locator("[data-extra='"+ea+"']")).to_be_visible()
 page.locator("[data-extra='"+ea+"']").check()
 if ex_day[:7]!=today.isoformat()[:7]:page.get_by_role("button",name="Próximo mês").click()
 date_button=page.locator("[data-date='"+ex_day+"']")
 expect(date_button).to_be_enabled(timeout=25000)
 date_button.click()
 expect(page.locator("#times [data-time='08:00']")).to_be_visible()
 note=page.locator("#booking textarea[name=note]")
 note.fill("Rascunho isolado cliente")
 r=core("manual_booking",dict(customer_id=cb,service_id="molde-f1",day=ex_day,start_time="08:00",request_id=rid(),intake_reconfirmed=True))
 try:
  expect(page.locator("#times [data-time='08:00']")).to_have_count(0,timeout=45000)
  expect(note).to_have_value("Rascunho isolado cliente")
  expect(page.locator("[data-extra='"+ea+"']")).to_be_checked()
  expect(page.locator("[data-date='"+ex_day+"']")).to_have_attribute("aria-pressed","true")
 finally:act("booking_status",dict(id=r["id"],status="cancelled"),t2)
 page.locator("#intake-reconfirmed").check()
 page.locator("#times [data-time]").first.click()
 expect(page.locator("#review")).to_contain_text("Synthetic extra A")
 review=page.locator("#review").inner_text()
 save_extra(dict(extra_cfg,id=ea,price_cents=1700,regular_price_cents=2000,duration_minutes=45))
 expect(page.locator("#review")).to_have_text(review)
 page.goto(base+"index.html#conta")
 print("PHASE042 public polling preserves form, extra and selected day; authoritative hold summary PASS",flush=True)
 page.unroute_all(behavior="wait")
 browser.close()
 # Representative CRM pagination (synthetic only; measured, not a load/SLA claim).
 sql("insert into public.ls_customers(full_name,phone) select 'Volume QA '||i, '+5561888'||lpad(i::text,6,'0') from generate_series(1,1000) i")
 stamp=time.monotonic()
 volume=rpc("ls_admin_customers_filtered",dict(p_search="Volume QA",p_page=0,p_size=25,p_filter="all"),t2)
 assert volume["total"]==1000 and len(volume["rows"])==25
 next_volume=rpc("ls_admin_customers_filtered",dict(p_search="Volume QA",p_page=1,p_size=25,p_filter="all"),t2)
 assert not {x["id"] for x in volume["rows"]}&{x["id"] for x in next_volume["rows"]}
 print("PHASE043 synthetic 1000-customer CRM pagination PASS seconds="+str(round(time.monotonic()-stamp,3)),flush=True)
 # Verified identity linking after the original CRM matrix, preserving the original record.
 link_account,_=signup("phase043-link@qa.invalid","QA offline linked","+5561999800004")
 link_token=link_account["access_token"]
 assert rpc("ls_offline_link_status",token=link_token)["required"]
 rpc("ls_account_terms_accept",dict(p_version=version),link_token)
 rpc("ls_account",token=link_token,ok=False)
 issue=dict(p_customer=offline["id"],p_action="issue",p_email="phase043-link@qa.invalid",p_verified=True)
 rpc("ls_admin_offline_link",issue,ta,False)
 rpc("ls_admin_offline_link",dict(issue,p_verified=False),t2,False)
 invite=rpc("ls_admin_offline_link",issue,t2)["code"]
 rpc("ls_offline_link_claim",dict(p_code=invite),ta,False)
 rpc("ls_admin_offline_link",dict(p_customer=offline["id"],p_action="revoke"),t2)
 rpc("ls_offline_link_claim",dict(p_code=invite),link_token,False)
 invite=rpc("ls_admin_offline_link",issue,t2)["code"]
 assert rpc("ls_offline_link_claim",dict(p_code=invite),link_token)["ok"]
 rpc("ls_offline_link_claim",dict(p_code=invite),link_token,False)
 assert not rpc("ls_offline_link_status",token=link_token)["required"]
 linked=rpc("ls_account",token=link_token)
 assert linked["profile"]["phone"]=="+5561999800004" and any(x["id"]==offbook["id"] for x in linked["bookings"])
 assert not rpc("ls_intake",dict(p_action="read"),link_token)["ready"]
 print("PHASE043 offline identity link, wrong identity, revoke, replay, retained appointment and fresh intake PASS",flush=True)
 browser=pw.chromium.launch()
 page=browser.new_page(viewport={"width":390,"height":900})
 page.route("**/*",intercept)
 page.goto(base+"admin3.html")
 recovery_probe=True
 page.get_by_role("button",name="Esqueci minha senha").click()
 page.get_by_label("E-mail",exact=True).fill("phase04-admin@qa.invalid")
 page.get_by_role("button",name="Enviar código").click()
 expect(page.get_by_role("heading",name="Verificar código")).to_be_visible()
 code=find_code("phase04-admin@qa.invalid","Recuperação de senha")
 page.get_by_label("Código numérico").fill("000000" if code!="000000" else "111111")
 page.get_by_role("button",name="Validar código").click()
 expect(page.get_by_text("Código inválido ou expirado.",exact=False)).to_be_visible()
 page.get_by_label("Código numérico").fill(code)
 page.get_by_role("button",name="Validar código").click()
 expect(page.get_by_role("heading",name="Segundo fator de recuperação")).to_be_visible()
 assert page.locator("#admin-recovery [name=factor]").input_value()==factor["id"]
 assert page.evaluate("localStorage.getItem("+json.dumps("luence.session.v1."+origin)+")") is None
 auth("verify",dict(email="phase04-admin@qa.invalid",token=code,type="recovery"),ok=False)
 # Avoid rollover during network round-trip; no reused TOTP.
 while int(time.time())%30>=25: time.sleep(1)
 recovery_totp=totp(factor["totp"]["secret"])
 page.get_by_label("Código do autenticador").fill(recovery_totp)
 page.get_by_role("button",name="Validar autenticador").click()
 try:
  expect(page.get_by_role("heading",name="Definir nova senha")).to_be_visible()
 except Exception:
  print("Recovery MFA status:",page.locator("[data-status]").all_text_contents(),flush=True)
  raise
 assert len(recovery_tokens)==1
 assert not rpc("ls_admin_access",token=recovery_tokens[0])["allowed"]
 rpc("ls_admin_read",dict(p_section="agenda"),recovery_tokens[0],False)
 recovery_tokens.clear()
 recovery_probe=False
 print("PHASE043 recovery AAL2 token cannot access administrative RPC PASS",flush=True)
 page.get_by_label("Nova senha",exact=True).fill("NewAdminQA!2026")
 page.get_by_label("Confirmar senha",exact=True).fill("NewAdminQA!2026")
 page.get_by_role("button",name="Alterar senha").click()
 try:
  expect(page.get_by_role("heading",name="Administração",exact=True)).to_be_visible()
 except Exception:
  print("Recovery final status:",page.locator("[data-status]").all_text_contents(),flush=True)
  raise
 assert page.evaluate("localStorage.getItem("+json.dumps("luence.session.v1."+origin)+")") is None
 auth("token?grant_type=password",dict(email="phase04-admin@qa.invalid",password="QaStrong!2026"),ok=False)
 page.get_by_label("E-mail",exact=True).fill("phase04-admin@qa.invalid")
 page.get_by_label("Senha",exact=True).fill("NewAdminQA!2026")
 page.get_by_role("button",name="Entrar",exact=True).click()
 expect(page.get_by_role("heading",name="Segundo fator")).to_be_visible()
 assert page.locator("#mfa [name=factor]").input_value()==factor["id"]
 print("PHASE043 recovery password replaced, previous password rejected, ordinary login requires MFA PASS",flush=True)
 while totp(factor["totp"]["secret"])==recovery_totp or int(time.time())%30>=25: time.sleep(1)
 page.get_by_label("Código de seis dígitos").fill(totp(factor["totp"]["secret"]))
 page.locator("#mfa").get_by_role("button",name="Validar",exact=True).click()
 try:
  expect(page.get_by_role("heading",name="Hoje",exact=True)).to_be_visible(timeout=25000)
 except Exception:
  print("Normal MFA status:",page.locator("[data-status]").all_text_contents(),flush=True)
  raise
 print("PHASE042 actual administrator recovery, old password rejection and mandatory MFA PASS",flush=True)
 page.unroute_all(behavior="wait")
 browser.close()
 provider_http.dispose()
server.shutdown()
time.sleep(max(0,clock+305-time.monotonic()))
assert hold_start in public_slots(day), "Hold interval still occupied after actual elapsed 300 seconds"
rpc("ls_confirm_hold",dict(p_payload=dict(id=hold["id"])),tb,False)
print("PHASE04 elapsed hold expiry 300s PASS",flush=True)
