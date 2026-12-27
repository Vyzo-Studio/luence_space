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
def find_code(email,subject,previous=None):
    for _ in range(40):
        data=request("/api/v1/messages",base=MAIL,auth=False)
        for m in data.get("messages",[]):
            if subject not in m.get("Subject",""):continue
            if email.lower() not in json.dumps(m.get("To",[])).lower():continue
            detail=request("/api/v1/message/"+m["ID"],base=MAIL,auth=False)
            match=re.search(r"(?<![0-9])([0-9]{6})(?![0-9])",detail.get("Text","")+" "+detail.get("HTML",""))
            if match and match.group(1)!=previous:return match.group(1)
        time.sleep(.5)
    raise AssertionError("Expected local email not received")
def signup(email,name,phone):
    password="QaStrong!2026"
    auth("signup",dict(email=email,password=password,data=dict(full_name=name,phone=phone)))
    auth("token?grant_type=password",dict(email=email,password=password),ok=False)
    code=find_code(email,"verificação")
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

# Phase 02: current schema, real local Auth, PostgREST and Mailpit. No hosted writes.
# Start the 300-second OTP expiry clock before the rest of the acceptance tests.
expiry_email="phase02-expiry@qa.invalid"
auth("signup",dict(email=expiry_email,password="ExpiryStrong!2026",data=dict(full_name="QA Expiry",phone="+5561999990004")))
expiry_code=find_code(expiry_email,"verificação")
expiry_started=time.monotonic()
auth("resend",dict(email=expiry_email,type="signup"),ok=False)
print("LOCAL RESEND COOLDOWN PASS",flush=True)
auth("signup",dict(email="weak@qa.invalid",password="aaaaaaaa"),ok=False)
a,pwa=signup("phase02-a@qa.invalid","QA Cliente A","+5561999990002")
b,pwb=signup("phase02-b@qa.invalid","QA Cliente B","+5561999990003")
adm,pwadm=signup("phase02-admin@qa.invalid","QA Admin","+5561999990001")
ta,tb=a["access_token"],b["access_token"]
admin1=auth("token?grant_type=password",dict(email="phase02-admin@qa.invalid",password=pwadm))["access_token"]
uid=uuid.UUID(adm["user"]["id"])
sql(f"insert into public.luence_admin_users(user_id) values('{uid}')")
sql("update public.ls_release_flags set account_enabled=true,admin_enabled=true,booking_enabled=true,commercial_enabled=true,media_enabled=true,stock_enabled=true where id")
assert rpc("ls_admin_access",token=admin1)["mfa_required"]
rpc("ls_admin_read",dict(p_section="agenda"),admin1,False)
rpc("ls_admin_read",dict(p_section="agenda"),ta,False)
factor=auth("factors",dict(factor_type="totp",friendly_name="QA TOTP"),admin1)
challenge=auth("factors/"+factor["id"]+"/challenge",{},admin1)
admin2=auth("factors/"+factor["id"]+"/verify",dict(challenge_id=challenge["id"],code=totp(factor["totp"]["secret"])),admin1)["access_token"]
assert rpc("ls_admin_access",token=admin2)["allowed"]
assert not rpc("ls_operational_status")["booking_ready"]
profile=rpc("ls_account",token=ta)["profile"]
assert profile["full_name"]=="QA Cliente A" and profile["phone"]=="+5561999990002"
assert rpc("ls_account",token=ta)["profile"]==profile
assert rpc("ls_account",token=tb)["profile"]["full_name"]=="QA Cliente B"
print("ACCOUNT PROFILE PASS while booking closed",flush=True)
rpc("ls_schedule_control",dict(p_ready=True),admin2,False)
assert not rpc("ls_intake",dict(p_action="read"),ta)["policy_ready"]
# Numeric recovery actually delivered into isolated mail transport, and replay rejected.
auth("recover",dict(email="phase02-a@qa.invalid"))
code=find_code("phase02-a@qa.invalid","Recuperação de senha")
auth("verify",dict(email="phase02-a@qa.invalid",token="000000" if code!="000000" else "111111",type="recovery"),ok=False)
reset=auth("verify",dict(email="phase02-a@qa.invalid",token=code,type="recovery"))
auth("verify",dict(email="phase02-a@qa.invalid",token=code,type="recovery"),ok=False)
newpw="NewQa!2026Strong"
auth("user",dict(password=newpw),reset["access_token"],"PUT")
auth("token?grant_type=password",dict(email="phase02-a@qa.invalid",password=pwa),ok=False)
a=auth("token?grant_type=password",dict(email="phase02-a@qa.invalid",password=newpw))
a=auth("token?grant_type=refresh_token",dict(refresh_token=a["refresh_token"]))
ta=a["access_token"]
assert auth("user",None,ta,"GET")["email"]=="phase02-a@qa.invalid"
print("B01 LOCAL PASS: actual Auth, delivered local numeric OTP, replay, weak/old password, refresh and MFA",flush=True)
rpc("ls_admin_setup",dict(p_payload=dict(controller="QA synthetic controller",legal_email="qa@qa.invalid",retention="Synthetic isolated QA only.",confirmed=True)),admin2)
rpc("ls_intake_admin",dict(p_action="configure",p_payload=dict(legal_review=True,terms="Synthetic test terms only, never production text.",privacy_notice="Synthetic test privacy only, never production text.")),admin2)
def intake(token,last,phone,answer="no",consent=True):
    v=rpc("ls_intake",dict(p_action="read"),token)["version"]
    return rpc("ls_intake",dict(p_action="save",p_payload=dict(version=v,first_name="QA",last_name=last,phone=phone,answer=answer,terms=True,privacy=True,risk=True,adult=True,health_consent=consent)),token)
assert intake(ta,"A","+5561999990002")["ready"]
assert intake(tb,"B","+5561999990003","unknown")["pending_review"]
assert not rpc("ls_intake",dict(p_action="read"),tb)["ready"]
rpc("ls_intake_admin",dict(p_action="read"),ta,False)
q=rpc("ls_intake_admin",dict(p_action="read"),admin2)["queue"]
assert len(q)==1
rpc("ls_intake_admin",dict(p_action="review",p_payload=dict(customer_id=q[0]["customer_id"],reviewed=True)),admin2)
assert rpc("ls_intake",dict(p_action="read"),tb)["ready"]
print("B02 LOCAL PASS: policy gate, versioned intake, review and private admin access",flush=True)
# No fake durations in production. The fixture intentionally leaves two active services unconfigured.
rpc("ls_schedule_control",dict(p_ready=True),admin2)
assert rpc("ls_operational_status")["booking_ready"]
today=datetime.datetime.now(ZoneInfo("America/Sao_Paulo")).date()
def parity(d): return d.day%2==((d.year-2026)*12+d.month-12)%2
day=next(today+datetime.timedelta(days=i) for i in range(1,12) if parity(today+datetime.timedelta(days=i)))
other=next(today+datetime.timedelta(days=i) for i in range(1,12) if not parity(today+datetime.timedelta(days=i)))
day=day.isoformat();other=other.isoformat()
def slots(d,s="molde-f1"):return [x["start_time"] for x in rpc("ls_slots",dict(p_service=s,p_day=d))]
assert slots(day)[0]=="08:00" and slots(day)[-1]=="16:00"
assert not slots(other) and not slots(day,"blindagem") and not slots(day,"banho-de-gel")
assert not slots((today+datetime.timedelta(days=31)).isoformat())
month=day[:7]+"-01"
states={x["day"]:x["state"] for x in rpc("ls_calendar_month",dict(p_service="molde-f1",p_month=month),ta)}
assert states[day]=="available"
print("B03 LOCAL PASS: monthly parity, server slots, horizon, duration-specific final start",flush=True)
def make_hold(token,start="08:00",service="molde-f1",d=day):
    return rpc("ls_hold",dict(p_payload=dict(service_id=service,day=d,start_time=start,request_id=rid(),intake_reconfirmed=True)),token)
# Cross-service overlap; configure duration only in isolated QA.
act("duration",dict(service_id="blindagem",duration=60),admin2)
def compete(item):
    token,start,service=item
    try:return token,make_hold(token,start,service)
    except AssertionError:return token,None
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
    result=list(pool.map(compete,[(ta,"08:00","molde-f1"),(tb,"08:30","blindagem")]))
wins=[x for x in result if x[1]]
assert len(wins)==1,result
winner,hold=wins[0];loser=tb if winner==ta else ta
assert hold["status"]=="held" and hold["expires_at"]
rpc("ls_confirm_hold",dict(p_payload=dict(id=hold["id"])),loser,False)
book=rpc("ls_confirm_hold",dict(p_payload=dict(id=hold["id"])),winner)
assert book["id"]==hold["id"] and book["status"]=="pending"
assert rpc("ls_confirm_hold",dict(p_payload=dict(id=hold["id"])),winner)["id"]==hold["id"]
assert any(x["id"]==book["id"] for x in rpc("ls_account",token=winner)["bookings"])
assert not any(x["id"]==book["id"] for x in rpc("ls_account",token=loser)["bookings"])
record=next(x for x in rpc("ls_admin_read",dict(p_section="agenda"),admin2)["bookings"] if x["id"]==book["id"])
act("booking_status",dict(id=book["id"],status="confirmed"),admin2)
assert next(x for x in rpc("ls_account",token=winner)["bookings"] if x["id"]==book["id"])["status"]=="confirmed"
account("cancel",dict(booking_id=book["id"]),loser,False)
# Invalid reschedule must preserve previous date/time; successful reschedule retains ID.
account("reschedule",dict(booking_id=book["id"],service_id=record["service_id"],day=day,start_time="18:30",intake_reconfirmed=True),winner,False)
same=next(x for x in rpc("ls_account",token=winner)["bookings"] if x["id"]==book["id"])
assert same["start_time"]==record["start_time"]
assert account("reschedule",dict(booking_id=book["id"],service_id=record["service_id"],day=day,start_time="14:00",intake_reconfirmed=True),winner)["id"]==book["id"]
account("cancel",dict(booking_id=book["id"]),winner)
assert next(x for x in rpc("ls_admin_read",dict(p_section="agenda"),admin2)["bookings"] if x["id"]==book["id"])["status"]=="cancelled"
# Expiry tested with server-owned timestamp adjusted in the isolated fixture (not a five-minute elapsed proof).
expired=make_hold(ta)
sql("update public.ls_bookings set expires_at=now()-interval '1 second' where id='"+str(uuid.UUID(expired["id"]))+"'")
rpc("ls_confirm_hold",dict(p_payload=dict(id=expired["id"])),ta,False)
assert "08:00" in slots(day)
print("B04/B05 LOCAL PASS: overlapping concurrent hold, idempotent confirmation, expiry, cross-user isolation, admin visibility, cancel/reschedule",flush=True)
exc=act("exception",dict(day=day,kind="block",start_time="08:00",end_time="10:30",reason="QA"),admin2)
assert "08:00" not in slots(day)
act("remove_exception",dict(id=exc["id"]),admin2)
assert "08:00" in slots(day)
opening=act("exception",dict(day=other,kind="open",start_time="08:00",end_time="11:00",reason="QA"),admin2)
assert "08:00" in slots(other)
act("remove_exception",dict(id=opening["id"]),admin2)
assert not slots(other)
print("B06 LOCAL PASS: real authorized duration and interval exceptions",flush=True)
auth("logout",{},ta,ok=True)
# Test elapsed expiry against the unchanged 300-second provider configuration.
time.sleep(max(0,expiry_started+305-time.monotonic()))
auth("verify",dict(email=expiry_email,token=expiry_code,type="signup"),ok=False)
auth("resend",dict(email=expiry_email,type="signup"))
new_code=find_code(expiry_email,"verificação",previous=expiry_code)
auth("verify",dict(email=expiry_email,token=expiry_code,type="signup"),ok=False)
assert auth("verify",dict(email=expiry_email,token=new_code,type="signup")).get("access_token")
auth("verify",dict(email=expiry_email,token=new_code,type="signup"),ok=False)
print("B05 LOCAL OTP EXPIRED AFTER 300 SECONDS; RESEND AND REPLAY REJECTION PASS",flush=True)
print("PHASE02 ISOLATED PROVIDER PASS — not hosted acceptance",flush=True)
