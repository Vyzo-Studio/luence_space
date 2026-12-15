"""Owner-run hosted Auth validation. No public feature flags changed, no secrets printed.
Requires Python 3 and a NEW controlled external mailbox; no admin/customer identity."""
import getpass,json,pathlib,re,secrets,string,urllib.request,urllib.error
from datetime import datetime,timezone
SRC=pathlib.Path(__file__).resolve().parents[1]/"src/config.mjs"
s=SRC.read_text()
URL="https://ftczbzgpezammxnjtyri.supabase.co"
assert URL in s
KEY=re.search(r'publishableKey\s*:\s*"(sb_publishable_[^"]+)"',s)[1]
def call(path,body=None,token=None,method=None,expect_ok=True):
 headers={"apikey":KEY,"Content-Type":"application/json"}
 if token:headers["Authorization"]="Bearer "+token
 req=urllib.request.Request(URL+"/auth/v1/"+path,headers=headers,data=json.dumps(body).encode() if body is not None else None,method=method or ("POST" if body is not None else "GET"))
 try:
  with urllib.request.urlopen(req,timeout=20) as r: status=r.status;raw=r.read();data=json.loads(raw) if raw else {}
 except urllib.error.HTTPError as e:
  status=e.code;data={}
 if (200<=status<300)!=expect_ok:raise RuntimeError(f"{path.split('?')[0]}: unexpected HTTP {status}; stop and check provider configuration.")
 return data
def pw():return "Qa!9"+''.join(secrets.choice(string.ascii_letters+string.digits) for _ in range(24))
def otp(prompt):
 code=getpass.getpass(prompt).strip()
 if not re.fullmatch(r'[0-9]{6,10}',code):raise RuntimeError("Numeric code required; do not paste links.")
 return code
if input("Confirm approved account privacy/terms, provider policy, authorized fresh mailbox and cleanup (YES): ").strip()!="YES":raise SystemExit("Cancelled.")
email=input("New external test mailbox (never an existing customer or administrator): ").strip().lower()
if not re.fullmatch(r'[^\s@]+@[^\s@]+\.[^\s@]+',email):raise SystemExit("Invalid mailbox.")
settings=call("settings");assert settings.get("external",{}).get("email") is True and settings.get("disable_signup") is False and settings.get("mailer_autoconfirm") is False,"Provider email signup/confirmation not ready"
old=pw();new=pw();token=None
try:
 call("signup",{"email":email,"password":"aaaaaaaa"},expect_ok=False)
 call("signup",{"email":email,"password":old,"data":{"full_name":"QA controlled test"}})
 call("token?grant_type=password",{"email":email,"password":old},expect_ok=False)
 code=otp("Enter delivered signup code (hidden): ")
 verified=call("verify",{"email":email,"token":code,"type":"signup"});token=verified["access_token"]
 assert call("user",token=token).get("email_confirmed_at"),"Email not confirmed"
 call("verify",{"email":email,"token":code,"type":"signup"},expect_ok=False)
 session=call("token?grant_type=password",{"email":email,"password":old});token=session["access_token"]
 fresh=call("token?grant_type=refresh_token",{"refresh_token":session["refresh_token"]});token=fresh["access_token"]
 assert call("user",token=token).get("email_confirmed_at")
 call("logout?scope=global",{},token);token=None
 input("Press Enter after provider resend cooldown has elapsed (at least 60 seconds or configured value).")
 call("recover",{"email":email})
 code=otp("Enter delivered recovery code (hidden): ")
 reset=call("verify",{"email":email,"token":code,"type":"recovery"});token=reset["access_token"]
 call("verify",{"email":email,"token":code,"type":"recovery"},expect_ok=False)
 call("user",{"password":new},token,method="PUT")
 call("logout?scope=global",{},token);token=None
 call("token?grant_type=password",{"email":email,"password":old},expect_ok=False)
 session=call("token?grant_type=password",{"email":email,"password":new});token=session["access_token"]
 call("logout?scope=global",{},token);token=None
 print("HOSTED AUTH PASS (interactive owner-run):",datetime.now(timezone.utc).isoformat(),"signup, numeric delivered OTPs, reuse rejection, weak/old password rejection, refresh, logout. Not booking acceptance.")
finally:
 if token:
  try:call("logout?scope=global",{},token)
  except Exception:pass
 print("Review and remove only the dedicated synthetic test identity in Auth > Users. No automatic deletion performed.")
