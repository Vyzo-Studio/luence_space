"""Real browser UI, no mocked signup, login or availability; production writes prohibited."""
import os,pathlib,base64
from playwright.sync_api import sync_playwright,expect
URL=os.environ.get("LUENCE_TEST_URL","http://127.0.0.1:8000/luence_space/")
OUT=pathlib.Path("test-results/phase02");OUT.mkdir(parents=True,exist_ok=True)
def capture(page,label):
 page.wait_for_function("()=>!document.querySelector('[data-reveal-state=active]')")
 im=page.screenshot(path=str(OUT/(label+".jpg")),type="jpeg",quality=78,full_page=True)
 if label in ("chromium-390-light-login","webkit-390-dark-signup"):
  print("PHASE02_IMAGE "+label+" "+base64.b64encode(im).decode(),flush=True)
with sync_playwright() as p:
 for name in ("chromium","webkit","firefox"):
  browser=getattr(p,name).launch(executable_path=os.getenv("CHROMIUM_PATH") if name=="chromium" else None)
  for width in (320,360,390,430,768,1024,1440):
   for theme in ("light","dark"):
    ctx=browser.new_context(viewport={"width":width,"height":844})
    page=ctx.new_page()
    errors=[];page.on("pageerror",lambda e:errors.append(str(e)))
    writes=[]
    page.on("request",lambda r:writes.append(r.url) if '/auth/v1/' in r.url and r.method not in ('GET','OPTIONS') else None)
    page.route("**/auth/v1/**",lambda route:route.abort() if route.request.method not in ('GET','OPTIONS') else route.continue_())
    page.add_init_script("localStorage.setItem('luence.theme','"+theme+"')")
    page.goto(URL+"#conta",wait_until="domcontentloaded")
    expect(page.get_by_role("heading",name="Acesse sua conta")).to_be_visible()
    cfg=page.evaluate("async()=>{const c=(await import(new URL('./src/config.mjs',location.href).href)).config;return {signup:!!(c.accountEnabled&&c.writesEnabled&&c.signupEnabled),recovery:!!(c.accountEnabled&&c.writesEnabled&&c.recoveryEnabled)}}")
    expect(page.get_by_text("Ainda não possui uma conta?",exact=False)).to_be_visible()
    expect(page.get_by_text("Já tenho conta — Entrar",exact=True)).to_have_count(0)
    expect(page.locator("#auth input[name=first_name]")).to_have_count(0)
    expect(page.locator("#auth [name=email]")).to_have_attribute("autocomplete","email")
    expect(page.locator("#auth [name=password]")).to_have_attribute("autocomplete","current-password")
    page.get_by_role("button",name="Mostrar senha").click()
    expect(page.locator("#auth [name=password]")).to_have_attribute("type","text")
    page.get_by_role("button",name="Ocultar senha").click()
    if width==390:capture(page,f"{name}-{width}-{theme}-login")
    page.get_by_role("link",name="Cadastre-se").click()
    expect(page.get_by_role("heading",name="Crie sua conta")).to_be_visible()
    if not cfg["signup"]:
     expect(page.get_by_text("Novos cadastros temporariamente indisponíveis",exact=False)).to_be_visible()
     expect(page.locator("#auth")).to_be_hidden()
     page.locator(".auth-card summary").click()
     expect(page.get_by_role("button",name="Criar minha conta")).to_be_disabled()
    else:
     expect(page.locator("#auth")).to_be_visible()
    for n in ("first_name","last_name","phone","email","password","confirm","account_ack"):expect(page.locator("#auth [name="+n+"]")).to_have_count(1)
    assert page.evaluate("document.documentElement.scrollWidth<=innerWidth+1")
    if width==390:capture(page,f"{name}-{width}-{theme}-signup")
    for key,value in dict(first_name="Ana",last_name="Silva",phone="61999998888",email="ana@example.invalid",password="Exemplo!23",confirm="Exemplo!23").items():
     field=page.locator("#auth [name="+key+"]")
     field.press_sequentially(value)
     expect(field).to_have_value("(61) 99999-8888" if key=="phone" else value)
    page.locator("[name=account_ack]").check()
    expect(page.locator("[data-checks]")).to_contain_text("✓ Senhas iguais")
    page.get_by_role("button",name="Mostrar senhas").click()
    expect(page.locator("[name=confirm]")).to_have_attribute("type","text")
    page.get_by_role("button",name="Ocultar senhas").click()
    if not cfg["signup"]:
     page.locator("[name=confirm]").press("Enter")
     expect(page.locator("#auth [type=submit]")).to_be_disabled()
    else:
     expect(page.locator("#auth [type=submit]")).to_be_enabled()
     # No actual signup POST in a read-only smoke test; invalid acceptance
     # must block submission. Positive journey uses a controlled mailbox.
     page.locator("[name=account_ack]").uncheck()
     page.locator("[name=confirm]").press("Enter")
    page.go_back();expect(page.get_by_role("heading",name="Acesse sua conta")).to_be_visible()
    page.go_forward();expect(page.get_by_role("heading",name="Crie sua conta")).to_be_visible()
    page.get_by_role("link",name="Entrar",exact=True).click()
    expect(page.get_by_role("heading",name="Acesse sua conta")).to_be_visible()
    page.get_by_role("link",name="Esqueci minha senha").click()
    expect(page.get_by_role("heading",name="Recupere sua senha")).to_be_visible()
    if not cfg["recovery"]:
     expect(page.locator("#auth")).to_be_hidden()
     page.locator(".auth-card summary").click()
     expect(page.get_by_role("button",name="Solicitar código")).to_be_disabled()
     page.locator("#auth [name=email]").fill("ana@example.invalid")
     page.locator("#auth [name=email]").press("Enter")
     expect(page.locator("#auth [name=email]")).to_have_value("ana@example.invalid")
    else:
     expect(page.locator("#auth")).to_be_visible()
     page.locator("#auth [name=email]").fill("invalid")
     page.locator("#auth [name=email]").press("Enter")
     expect(page.locator("#auth [name=email]")).to_have_value("invalid")
    page.goto(URL,wait_until="domcontentloaded")
    service=page.locator(".service-card").filter(has=page.get_by_role("heading",name="Molde F1",exact=True))
    service.get_by_role("button").click()
    expect(page.get_by_role("heading",name="Acesse sua conta")).to_be_visible()
    expect(page.get_by_text("Seu agendamento",exact=True)).to_be_visible()
    page.get_by_role("link",name="Cadastre-se").click()
    expect(page.get_by_text("Molde F1",exact=False)).to_be_visible()
    page.reload(wait_until="domcontentloaded");expect(page.get_by_role("heading",name="Crie sua conta")).to_be_visible()
    assert page.evaluate("JSON.parse(sessionStorage.getItem('luence.booking.intent')).service")=="molde-f1"
    assert page.evaluate("JSON.parse(sessionStorage.getItem('luence.booking.intent')).resume") is True
    assert page.locator("#booking").count()==0
    assert not writes,writes
    assert not errors,errors
    print("PHASE02_AUTH_UI_PASS",name,width,theme,flush=True)
    ctx.close()
  page=browser.new_page();page.goto(URL+"admin3.html");expect(page.get_by_role("heading",name="Administração")).to_be_visible();expect(page.locator("#admin-nav")).to_be_hidden();browser.close()
