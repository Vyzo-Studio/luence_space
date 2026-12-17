"""Only creates isolated local CLI config in CI; never links a hosted project."""
from pathlib import Path
import re
p=Path("supabase/config.toml")
s=p.read_text()
def set_option(section,key,value):
    global s
    pattern=rf"(?ms)^(\[{re.escape(section)}\]\s*\n)(.*?)(?=^\[|\Z)"
    m=re.search(pattern,s)
    if not m: raise RuntimeError("Missing generated section "+section)
    body=m.group(2)
    if re.search(rf"(?m)^{re.escape(key)}\s*=",body):
        body=re.sub(rf"(?m)^{re.escape(key)}\s*=.*$",f"{key} = {value}",body,count=1)
    else:body=f"{key} = {value}\n"+body
    s=s[:m.start()]+m.group(1)+body+s[m.end():]
set_option("auth","minimum_password_length","8")
set_option("auth","password_requirements",'"lower_upper_letters_digits_symbols"')
set_option("auth.email","enable_confirmations","true")
set_option("auth.email","max_frequency",'"60s"')
set_option("auth.email","otp_length","6")
set_option("auth.email","otp_expiry","300")
set_option("auth.mfa.totp","enroll_enabled","true")
set_option("auth.mfa.totp","verify_enabled","true")
s+='\n[auth.email.template.confirmation]\nsubject = "Seu código de verificação | Luence Space"\ncontent_path = "./supabase/templates/confirmation.html"\n[auth.email.template.recovery]\nsubject = "Recuperação de senha | Luence Space"\ncontent_path = "./supabase/templates/recovery.html"\n'
s+='\n[functions.luence-media]\nverify_jwt = false\n'
p.write_text(s)
