"""Real local Supabase Auth/PostgREST/Mailpit integration. Never targets production."""
import base64, concurrent.futures, datetime, hashlib, hmac, json, os, re, struct, subprocess, time, urllib.request, urllib.error, uuid
from urllib.parse import urlparse
from zoneinfo import ZoneInfo
STATUS=json.load(open("/tmp/luence-supabase-status.json"))
URL=STATUS.get("API_URL","http://127.0.0.1:54321").rstrip("/")
MAIL=STATUS.get("MAILPIT_URL",STATUS.get("INBUCKET_URL","http://127.0.0.1:54324")).rstrip("/")
KEY=STATUS.get("PUBLISHABLE_KEY") or STATUS["ANON_KEY"]
DB=STATUS.get("DB_URL","postgresql://postgres:postgres@127.0.0.1:54322/postgres")
for addr in (URL,MAIL,DB):
    assert urlparse(addr).hostname in ("localhost","127.0.0.1"),"Hosted environment forbidden"
def request(path,body=None,token=None,method=None,ok=True,base=URL,auth=True):
    data=json.dumps(body).encode() if body is not None else None
    headers={"Content-Type":"application/json"}
    if auth:
        headers["apikey"]=KEY
        if token:headers["Authorization"]="Bearer "+token
        elif KEY.count(".")==2:headers["Authorization"]="Bearer "+KEY
    req=urllib.request.Request(base+path,data=data,headers=headers,method=method or ("POST" if data is not None else "GET"))
    try:
        with urllib.request.urlopen(req,timeout=25) as r:
            code=r.status;raw=r.read();result=json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        code=e.code
        try:result=json.loads(e.read())
        except:result={}
    if ok and not 200<=code<300:raise AssertionError(f"{path}: HTTP {code}, code={result.get('code',result.get('error_code','unknown'))}, message={result.get('message','')[:300] if path.startswith('/rest/v1/rpc/') else ''}")
    if not ok and 200<=code<300:raise AssertionError(path+" unexpectedly accepted")
    return result
def auth(path,body,token=None,method=None,ok=True):return request("/auth/v1/"+path,body,token,method,ok)
def rpc(name,p=None,token=None,ok=True):return request("/rest/v1/rpc/"+name,p or {},token,ok=ok)
def sql(q):
    subprocess.run(["psql",DB,"-v","ON_ERROR_STOP=1","-q","-c",q],check=True,stdout=subprocess.DEVNULL)
def find_code(email,subject):
    for _ in range(40):
        data=request("/api/v1/messages",base=MAIL,auth=False)
        for m in data.get("messages",[]):
            if subject not in m.get("Subject",""):continue
            if email.lower() not in json.dumps(m.get("To",[])).lower():continue
            detail=request("/api/v1/message/"+m["ID"],base=MAIL,auth=False)
            match=re.search(r"(?<![0-9])([0-9]{6})(?![0-9])",detail.get("Text","")+" "+detail.get("HTML",""))
            if match:return match.group(1)
        time.sleep(.5)
    raise AssertionError("Expected local email not received")
def signup(email,name,phone):
    password="QaStrong!2026"
    auth("signup",dict(email=email,password=password,data=dict(full_name=name,phone=phone)))
    auth("token?grant_type=password",dict(email=email,password=password),ok=False)
    code=find_code(email,"Confirmação")
    wrong="000000" if code!="000000" else "111111"
    auth("verify",dict(email=email,token=wrong,type="signup"),ok=False)
    session=auth("verify",dict(email=email,token=code,type="signup"))
    assert session.get("access_token")
    auth("verify",dict(email=email,token=code,type="signup"),ok=False)
    return session,password
def act(action,payload,token,ok=True):return rpc("ls_admin_action",dict(p_action=action,p_payload=payload),token,ok)
def account(action,payload,token,ok=True):return rpc("ls_account_action",dict(p_action=action,p_payload=payload),token,ok)
def rid():return str(uuid.uuid4())
def totp(secret):
    key=base64.b32decode(secret+"="*((8-len(secret)%8)%8))
    msg=struct.pack(">Q",int(time.time())//30)
    digest=hmac.new(key,msg,hashlib.sha1).digest();offset=digest[-1]&15
    return str((struct.unpack(">I",digest[offset:offset+4])[0]&0x7fffffff)%1000000).zfill(6)
auth("signup",dict(email="weak@qa.invalid",password="aaaaaaaa"),ok=False)
a,pwa=signup("a@qa.invalid","QA Cliente A","+5561999990002")
b,pwb=signup("b@qa.invalid","QA Cliente B","+5561999990003")
adm,pwadm=signup("admin@qa.invalid","QA Admin","+5561999990001")
ta,tb,tadmin=a["access_token"],b["access_token"],adm["access_token"]
uid=uuid.UUID(adm["user"]["id"])
sql(f"insert into public.luence_admin_users(user_id) values('{uid}')")
assert rpc("ls_admin_access",token=tadmin)["mfa_required"]
assert not rpc("ls_admin_access",token=ta)["allowed"]
rpc("ls_admin_read",dict(p_section="clientes"),ta,False)
factor=auth("factors",dict(factor_type="totp",friendly_name="QA TOTP"),tadmin)
challenge=auth("factors/"+factor["id"]+"/challenge",{},tadmin)
mfa=auth("factors/"+factor["id"]+"/verify",dict(challenge_id=challenge["id"],code=totp(factor["totp"]["secret"])),tadmin)
tadmin=mfa["access_token"]
# AAL2 is not sufficient until the server release flags authorize the feature.
assert not rpc("ls_admin_access",token=tadmin)["allowed"]
rpc("ls_admin_read",dict(p_section="clientes"),tadmin,False)
rpc("ls_account",token=ta,ok=False)
sql("update public.ls_release_flags set account_enabled=true,admin_enabled=true,booking_enabled=true,commercial_enabled=true,media_enabled=true,stock_enabled=true where id")
assert rpc("ls_admin_access",token=tadmin)["allowed"]
print("PASS SERVER RELEASE GATES: default deny, explicit isolated fixture activation",flush=True)
print("PASS REAL AUTH: signup, received numeric email, wrong/reused OTP, password policy, MFA",flush=True)
today=datetime.datetime.now(ZoneInfo("America/Sao_Paulo")).date()
day=(today+datetime.timedelta(days=1)).isoformat()
date_end=(today+datetime.timedelta(days=30)).isoformat()
rpc("ls_account",token=ta);rpc("ls_account",token=tb)
catalog=rpc("ls_catalog");assert len(catalog)==4
assert all(p["promotional"] for p in catalog)
assert all(p["inclusions"]==(["Esmaltação","Cutilagem russa"] if p["id"]!="banho-de-gel" else []) for p in catalog)
assert rpc("ls_slots",dict(p_service="molde-f1",p_day=day))==[]
act("schedule",dict(anchor=day,start_time="08:00",end_time="18:00",step=30,horizon=30,hold=5,verified="on"),tadmin)
for service in ("alongamento","blindagem","banho-de-gel"):act("duration",dict(service_id=service,duration=60),tadmin)
sql("update public.ls_schedule set release_ready=true where id")
def try_hold(token):
    try:return (token,rpc("ls_hold",dict(p_payload=dict(service_id="alongamento",day=day,start_time="08:00",request_id=rid())),token))
    except AssertionError:return (token,None)
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
    results=list(pool.map(try_hold,[ta,tb]))
winners=[x for x in results if x[1]]
assert len(winners)==1,"Concurrent same-slot hold must have exactly one winner"
winner,held=winners[0];loser=tb if winner==ta else ta
assert held["status"]=="held" and held.get("expires_at")
rpc("ls_confirm_hold",dict(p_payload=dict(id=held["id"],customer_name="Cliente QA",phone="+5561999990002")),loser,False)
rpc("ls_confirm_hold",dict(p_payload=dict(id=held["id"],customer_name="Cliente QA",phone="+5561999990002")),winner)
assert rpc("ls_account",token=loser)["bookings"]==[]
account("cancel",dict(booking_id=held["id"]),loser,False)
account("cancel",dict(booking_id=held["id"]),winner)
assert any(x["start_time"]=="08:00" for x in rpc("ls_slots",dict(p_service="alongamento",p_day=day)))
print("PASS REAL RPC: concurrent slot, hold confirmation, customer isolation, cancellation",flush=True)
clients=rpc("ls_admin_read",dict(p_section="clientes"),tadmin)["customers"]
ca=next(c["id"] for c in clients if c["user_id"]==a["user"]["id"])
lines=[dict(serviceId="alongamento",quantity=2,catalogUnit=8500,unit=7000),dict(serviceId="banho-de-gel",quantity=2,catalogUnit=7500,unit=6500)]
plan=act("create_plan",dict(customer_id=ca,title="QA R$260",valid_until=date_end,terms="QA",lines=lines,package_discount=1000,expected_total=26000,request_id=rid()),tadmin)["id"]
act("plan_receipt",dict(plan_id=plan,amount_cents=10000,method="pix",request_id=rid()),tadmin)
act("issue_code",dict(plan_id=plan),tadmin,False)
act("plan_receipt",dict(plan_id=plan,amount_cents=16000,method="card",request_id=rid()),tadmin)
code=act("issue_code",dict(plan_id=plan),tadmin)["code"]
account("claim",dict(code=code),tb,False)
account("claim",dict(code=code),ta)
account("claim",dict(code=code),ta,False)
owned=next(p for p in rpc("ls_account",token=ta)["plans"] if p["id"]==plan)
line=next(l["id"] for l in owned["lines"] if l["service_id"]=="alongamento")
h=rpc("ls_hold",dict(p_payload=dict(service_id="alongamento",day=day,start_time="09:00",plan_line_id=line,request_id=rid())),ta)
rpc("ls_confirm_hold",dict(p_payload=dict(id=h["id"],customer_name="QA Cliente A",phone="+5561999990002")),ta)
act("booking_status",dict(id=h["id"],status="confirmed"),tadmin)
act("booking_status",dict(id=h["id"],status="completed"),tadmin)
act("booking_status",dict(id=h["id"],status="completed"),tadmin)
assert rpc("ls_admin_read",dict(p_section="financeiro"),tadmin)["received_total"]==26000
own=next(p for p in rpc("ls_account",token=ta)["plans"] if p["id"]==plan)
bal=next(l for l in own["lines"] if l["service_id"]=="alongamento")
assert bal["available"]==1 and bal["used"]==1 and bal["reserved"]==0
act("refund_plan",dict(plan_id=plan,method="pix",reason="QA",request_id=rid()),tadmin,False)
assert rpc("ls_account",token=tb)["plans"]==[]
print("PASS REAL RPC: exact plan R$260, paid code, cross-user denial, consume once and no duplicate revenue",flush=True)
# Standalone completed booking, negotiated in person. Synthetic local DB only.
standalone=rpc("ls_hold",dict(p_payload=dict(service_id="alongamento",day=day,start_time="11:00",request_id=rid())),ta)
rpc("ls_confirm_hold",dict(p_payload=dict(id=standalone["id"],customer_name="QA Cliente A",phone="+5561999990002")),ta)
act("booking_status",dict(id=standalone["id"],status="confirmed"),tadmin)
act("booking_status",dict(id=standalone["id"],status="completed"),tadmin)
payment=dict(booking_id=standalone["id"],agreed_cents=7000,amount_cents=7000,method="pix",request_id=rid())
act("booking_receipt",payment,tadmin);act("booking_receipt",payment,tadmin)
assert rpc("ls_admin_read",dict(p_section="financeiro"),tadmin)["received_total"]==33000
assert next(s for s in rpc("ls_catalog") if s["id"]=="alongamento")["price_cents"]==8500
act("booking_receipt",dict(payment,request_id=rid()),tadmin,False)
act("booking_receipt",dict(payment,booking_id=h["id"],request_id=rid()),tadmin,False)
print("PASS REAL RPC: R$85 to R$70 standalone receipt, catalog unchanged, duplicate and prepaid denial",flush=True)
auth("recover",dict(email="a@qa.invalid"))
code=find_code("a@qa.invalid","Recuperação")
wrong="000000" if code!="000000" else "111111"
auth("verify",dict(email="a@qa.invalid",token=wrong,type="recovery"),ok=False)
recovery=auth("verify",dict(email="a@qa.invalid",token=code,type="recovery"))
auth("verify",dict(email="a@qa.invalid",token=code,type="recovery"),ok=False)
new="QaNew!Password2026"
auth("user",dict(password=new),recovery["access_token"],"PUT")
auth("logout?scope=global",{},recovery["access_token"])
auth("token?grant_type=password",dict(email="a@qa.invalid",password=pwa),ok=False)
assert auth("token?grant_type=password",dict(email="a@qa.invalid",password=new))["access_token"]
print("PASS REAL AUTH: delivered recovery OTP, invalid/reused rejection, changed password, old password rejected",flush=True)
# Real Storage/Edge checks: no direct bucket access, private drafts, publication and archive.
from PIL import Image
from io import BytesIO
def image_bytes(size,fmt):
    b=BytesIO();Image.new("RGB",(size,size),(180,151,121)).save(b,format=fmt);return b.getvalue()
original=image_bytes(120,"PNG");derivative=image_bytes(120,"JPEG");thumb=image_bytes(60,"JPEG")
def media_upload(kind,meta,token,orig=original,ok=True):
    boundary="qa-"+uuid.uuid4().hex;parts=[]
    for key,value in [("kind",kind),("meta",json.dumps(meta))]:
        parts.append(f"--{boundary}\r\nContent-Disposition: form-data; name=\"{key}\"\r\n\r\n{value}\r\n".encode())
    for name,content,mime,filename in [("original",orig,"image/png","original.png"),("image",derivative,"image/jpeg","image.jpg"),("thumb",thumb,"image/jpeg","thumb.jpg")]:
        parts.append(f"--{boundary}\r\nContent-Disposition: form-data; name=\"{name}\"; filename=\"{filename}\"\r\nContent-Type: {mime}\r\n\r\n".encode()+content+b"\r\n")
    data=b"".join(parts)+f"--{boundary}--\r\n".encode()
    req=urllib.request.Request(URL+"/functions/v1/luence-media",data=data,headers={"apikey":KEY,"Authorization":"Bearer "+token,"Content-Type":"multipart/form-data; boundary="+boundary})
    try:
        with urllib.request.urlopen(req,timeout=60) as r:status=r.status;result=json.loads(r.read())
    except urllib.error.HTTPError as e:status=e.code;result={}
    if ok:assert 200<=status<300,f"Media upload HTTP {status}"
    else:assert not 200<=status<300,"Invalid upload accepted"
    return result
def image_read(asset,token=None,ok=True,direct=False):
    path="/storage/v1/object/authenticated/luence-private-media/"+asset+"/image.jpg" if direct else "/functions/v1/luence-media?asset="+asset
    h={"apikey":KEY}
    if token:h["Authorization"]="Bearer "+token
    req=urllib.request.Request(URL+path,headers=h)
    try:
        with urllib.request.urlopen(req,timeout=30) as r:status=r.status;content=r.read()
    except urllib.error.HTTPError as e:status=e.code;content=b""
    if ok:assert status==200 and content[:2]==b"\xff\xd8",f"Expected JPEG, HTTP {status}"
    else:assert status!=200,"Private media leaked"
meta=dict(title="QA Look",alt="Synthetic test square",caption="QA",category="QA",service_id="alongamento",sort_order=0,consent=True)
media_upload("portfolio",meta,tb,ok=False)
media_upload("portfolio",meta,tadmin,orig=b"<svg>invalid</svg>",ok=False)
m=media_upload("portfolio",meta,tadmin)
image_read(m["media_id"],ok=False)
image_read(m["media_id"],tb,ok=False)
image_read(m["media_id"],tadmin)
image_read(m["media_id"],tadmin,ok=False,direct=True)
act("portfolio_publish",dict(id=m["id"]),tadmin)
image_read(m["media_id"])
assert len(rpc("ls_content")["portfolio"])==1
# Editing and replacing a published look must leave the old published revision visible.
replacement=media_upload("portfolio",dict(meta,replace_id=m["id"],title="QA replacement"),tadmin)
assert replacement["id"]==m["id"] and replacement["media_id"]!=m["media_id"]
assert rpc("ls_content")["portfolio"][0]["title"]=="QA Look"
image_read(m["media_id"])
image_read(replacement["media_id"],ok=False)
image_read(replacement["media_id"],tadmin)
draft=rpc("ls_admin_read",dict(p_section="site"),tadmin)["portfolio"][0]
assert draft["has_draft"] is True and draft["title"]=="QA replacement"
act("portfolio_edit",dict(id=m["id"],title="QA edited replacement",alt="QA test square",caption="QA new caption",category="QA",service_id="alongamento",sort_order=2),tadmin)
assert rpc("ls_content")["portfolio"][0]["title"]=="QA Look"
act("portfolio_publish",dict(id=m["id"]),tadmin)
assert rpc("ls_content")["portfolio"][0]["title"]=="QA edited replacement"
image_read(m["media_id"],ok=False)
image_read(replacement["media_id"])
act("portfolio_restore",dict(id=m["id"]),tadmin)
assert rpc("ls_content")["portfolio"][0]["title"]=="QA edited replacement"
act("portfolio_publish",dict(id=m["id"]),tadmin)
assert rpc("ls_content")["portfolio"][0]["title"]=="QA Look"
image_read(m["media_id"])
image_read(replacement["media_id"],ok=False)
act("portfolio_archive",dict(id=m["id"]),tadmin)
image_read(m["media_id"],ok=False)
# ta revoked during recovery; obtain a new actual session.
ta=auth("token?grant_type=password",dict(email="a@qa.invalid",password=new))["access_token"]
i=media_upload("inspiration",dict(description="QA private",consent=True),ta)
image_read(i["media_id"],ta)
image_read(i["media_id"],tb,ok=False)
image_read(i["media_id"],ok=False)
account("remove_inspiration",dict(id=i["id"]),ta)
image_read(i["media_id"],ta,ok=False)
print("PASS REAL STORAGE: invalid upload, admin access, draft privacy, publication/archive, private inspiration isolation",flush=True)
# Additional actual authenticated PostgREST operations, no production credentials.
assert rpc("ls_operational_status")["account_ready"] is True
rpc("ls_admin_ops",dict(p_action="list",p_payload={}),ta,False)
rpc("ls_customer_options",dict(p_action="save",p_payload=dict(shape="oval",finish="brilho",notes="QA",reminders=False)),ta)
rpc("ls_customer_options",dict(p_action="privacy",p_payload=dict(kind="correction",detail="QA request")),ta)
assert rpc("ls_customer_options",dict(p_action="read",p_payload={}),ta)["preferences"]["shape"]=="oval"
assert rpc("ls_customer_options",dict(p_action="read",p_payload={}),tb)["requests"]==[]
m=act("material",dict(name="QA material",unit="un",minimum=1),tadmin)["id"]
s=rpc("ls_admin_ops",dict(p_action="supplier",p_payload=dict(name="QA fornecedor")),tadmin)["id"]
purchase=dict(supplier_id=s,material_id=m,quantity=3,amount_cents=1234,method="pix",request_id=rid())
rpc("ls_admin_ops",dict(p_action="purchase",p_payload=purchase),tadmin)
rpc("ls_admin_ops",dict(p_action="purchase",p_payload=purchase),tadmin)
report=rpc("ls_reports",dict(p_from=today.isoformat(),p_to=today.isoformat()),tadmin)
assert report["expenses"]==1234
rpc("ls_admin_ops",dict(p_action="template",p_payload=dict(title="QA template",terms="",lines=lines,package_discount=1000)),tadmin)
assert len(rpc("ls_admin_ops",dict(p_action="list",p_payload={}),tadmin)["templates"])==1
rpc("ls_schedule_control",dict(p_ready=False),tadmin)
assert not rpc("ls_operational_status")["booking_ready"]
rpc("ls_schedule_control",dict(p_ready=True),tadmin)
assert rpc("ls_operational_status")["booking_ready"]
assert rpc("ls_public_business")=={}
rpc("ls_admin_setup",dict(p_payload=None),ta,False)
rpc("ls_admin_setup",dict(p_payload=dict(controller="QA Controller",legal_email="qa@example.invalid",whatsapp="+5561999990001",instagram="qa_only",retention="QA retention test",confirmed=True)),tadmin)
assert rpc("ls_public_business")["controller"]=="QA Controller"
assert rpc("ls_admin_setup",dict(p_payload=None),tadmin)["business"]["confirmed"] is True
print("PASS REAL OPERATIONS: schedule control, supplier purchase idempotency, reports, template, confirmed business configuration and privacy isolation",flush=True)
print("REAL LOCAL SUPABASE ACCEPTANCE SUBSET PASS",flush=True)

# Apply the new policy only after exercising historical contracts with the original schema.
for migration in ("monthly-retirement.sql","intake.sql","booking-refinement.sql","legacy-policy-hardening.sql"):
    subprocess.run(["psql",DB,"-v","ON_ERROR_STOP=1","-q","-f","supabase/candidates/"+migration],check=True,stdout=subprocess.DEVNULL)
time.sleep(3)
assert sorted(s["id"] for s in rpc("ls_catalog"))==["banho-de-gel","blindagem","molde-f1"]
assert not rpc("ls_operational_status")["booking_ready"]
rpc("ls_book",dict(p_payload={}),ok=False)
rpc("ls_intake",dict(p_action="read"),ok=False)
assert not rpc("ls_intake",dict(p_action="read"),ta)["policy_ready"]
rpc("ls_schedule_control",dict(p_ready=True),tadmin,False)
rpc("ls_intake_admin",dict(p_action="configure",p_payload=dict(terms="Synthetic QA terms, not production legal text.",privacy_notice="Synthetic QA privacy, not production legal text.",legal_review=True)),tadmin)
for tok,ans,last in [(ta,"no","A"),(tb,"yes","B")]:
    policy=rpc("ls_intake",dict(p_action="read"),tok)
    result=rpc("ls_intake",dict(p_action="save",p_payload=dict(version=policy["version"],first_name="QA",last_name=last,phone="+5561999990002",answer=ans,restrictions="Synthetic material",terms=True,privacy=True,risk=True,adult=True,health_consent=True)),tok)
    assert result["ready"]==(ans=="no")
rpc("ls_intake_admin",dict(p_action="read"),ta,False)
queue=rpc("ls_intake_admin",dict(p_action="read"),tadmin)["queue"]
assert len(queue)==1 and queue[0]["answer"]=="yes"
rpc("ls_intake_admin",dict(p_action="review",p_payload=dict(customer_id=queue[0]["customer_id"],reviewed=True)),tadmin)
assert rpc("ls_intake",dict(p_action="read"),tb)["ready"]
# Existing test schedule was confirmed in this isolated provider; the new migration preserves step/horizon/hold.
rpc("ls_schedule_control",dict(p_ready=True),tadmin)
assert rpc("ls_operational_status")["booking_ready"]
dd=today+datetime.timedelta(days=2)
while dd.day%2 != ((dd.year-2026)*12+dd.month-12)%2:dd+=datetime.timedelta(days=1)
# Fixture clock may precede the effective date on external runners; use a day within the configured horizon.
assert dd>=datetime.date(2026,12,1)
day2=dd.isoformat()
slots=rpc("ls_slots",dict(p_service="molde-f1",p_day=day2),ta)
assert any(x["start_time"]=="16:00" for x in slots)
assert not any(x["start_time"]>="16:30" for x in slots)
assert rpc("ls_slots",dict(p_service="alongamento",p_day=day2),ta)==[]
month=rpc("ls_calendar_month",dict(p_service="molde-f1",p_month=day2[:7]+"-01"),ta)
assert any(x["day"]==day2 and x["state"]=="available" for x in month)
payload=dict(service_id="molde-f1",day=day2,start_time="16:00",request_id=rid())
rpc("ls_hold",dict(p_payload=payload),ta,False)
rpc("ls_hold",dict(p_payload=dict(payload,intake_reconfirmed=True)),ok=False)
def try_new_hold(token):
    try:return (token,rpc("ls_hold",dict(p_payload=dict(payload,request_id=rid(),intake_reconfirmed=True)),token))
    except AssertionError:return (token,None)
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as ex:out=list(ex.map(try_new_hold,[ta,tb]))
assert sum(h is not None for _,h in out)==1
winner,hold=next((t,h) for t,h in out if h)
rpc("ls_confirm_hold",dict(p_payload=dict(id=hold["id"],customer_name="QA Cliente",phone="+5561999990002")),winner)
assert not any(x["start_time"]=="16:00" for x in rpc("ls_slots",dict(p_service="molde-f1",p_day=day2),winner))
print("PASS NEW REAL PROVIDER: verified account, private intake review, monthly policy, duration boundary, retired sale and concurrent reservation",flush=True)

# Same previously paid legacy plan still contains one unused Alongamento credit.
legacy=rpc("ls_booking_clients",token=tadmin)
legacy_client=next(c for c in legacy if c["legacy_lines"])
legacy_line=legacy_client["legacy_lines"][0]["id"]
legacy_payload=dict(customer_id=legacy_client["id"],service_id="alongamento",day=day2,start_time="08:00",intake_reconfirmed=True,request_id=rid())
act("manual_booking",legacy_payload,tadmin,False)
legacy_booking=act("manual_booking",dict(legacy_payload,plan_line_id=legacy_line,request_id=rid()),tadmin)
assert legacy_booking["status"]=="confirmed"
# Confirm actual advance receipt is protected and remains in ledger after cancellation.
bk=hold["id"]
act("booking_status",dict(id=bk,status="confirmed"),tadmin)
receipt=dict(booking_id=bk,agreed_cents=8500,amount_cents=8500,method="pix",request_id=rid())
act("booking_receipt",receipt,tadmin,False)
act("booking_receipt",dict(receipt,verified_payment=True),tadmin)
act("booking_receipt",dict(receipt,verified_payment=True),tadmin)
act("booking_status",dict(id=bk,status="cancelled"),tadmin)
assert any(x["id"]==bk and x["amount_cents"]==8500 for x in rpc("ls_admin_read",dict(p_section="financeiro"),tadmin)["cancelled_paid"])
print("PASS REAL LEGACY CREDIT AND VERIFIED ADVANCE RECEIPT",flush=True)
