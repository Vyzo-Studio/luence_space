"""Browser UI checks; all transport replies synthetic. No production requests or writes."""
import base64, json, os, pathlib, subprocess, time, re
from playwright.sync_api import sync_playwright, expect

OUT=pathlib.Path("test-results")
OUT.mkdir(exist_ok=True)
URL="http://127.0.0.1:8000/luence_space/"
SERVICES=[
 dict(id="molde-f1",name="Molde F1",price_cents=8500,duration_minutes=150,description="Dados sintéticos de QA"),
 dict(id="blindagem",name="Blindagem",price_cents=7500,duration_minutes=60,description="Dados sintéticos de QA"),
 dict(id="banho-de-gel",name="Banho de gel",price_cents=7500,duration_minutes=60,description="Dados sintéticos de QA")
]
BOOKING=dict(id="qa-book",service_id="molde-f1",service_name="Molde F1",customer_name="Cliente QA",day="2099-01-01",start_time="08:00",status="confirmed",price_cents=8500)
PROFILE=dict(full_name="Cliente QA",phone="+5561999990002")
def install_fixture(page,role):
    page.route("https://ftczbzgpezammxnjtyri.supabase.co/**",lambda r:r.abort())
    page.route(re.compile(r"/src/config\.mjs(?:\?.*)?$"),lambda r:r.fulfill(content_type="text/javascript",body='export const config=Object.freeze({url:"https://qa.supabase.co",publishableKey:"sb_publishable_SYNTHETIC_QA_ONLY",writesEnabled:true})'))
    def serve(r):
        req=r.request; path=req.url.split("qa.supabase.co",1)[-1].split("?")[0]
        headers={"access-control-allow-origin":"*","access-control-allow-headers":"*","access-control-allow-methods":"GET,POST,PUT,OPTIONS"}
        if req.method=="OPTIONS":
            return r.fulfill(status=204,headers=headers)
        data=None; status=200
        try: body=req.post_data_json if req.post_data else {}
        except: body={}
        if path=="/auth/v1/token":
            role["logged_in"]=True
            data=dict(access_token="qa-token",refresh_token="qa-refresh",expires_in=3600,user=dict(id="qa-user"))
        elif path=="/auth/v1/user":
            if role["logged_in"]: data=dict(id="qa-user",email_confirmed_at="2026-01-01T00:00:00Z")
            else: status=401;data={}
        elif path=="/auth/v1/logout":
            role["logged_in"]=False;data={}
        elif path.endswith("/ls_operational_status"):data=dict(booking_ready=True,account_ready=True,admin_ready=True)
        elif path.endswith("/ls_admin_setup"):data=dict(business={},schedule={},durations=SERVICES)
        elif path.endswith("/ls_public_business"):data={}
        elif path.endswith("/ls_admin_ops"):data=dict(templates=[],suppliers=[],purchases=[],privacy=[])
        elif path.endswith("/ls_customer_options"):data=dict(preferences={},requests=[],notices=[])
        elif path.endswith("/ls_intake"):data=dict(policy_ready=True,ready=True)
        elif path.endswith("/ls_intake_admin"):data=dict(configured=False,queue=[])
        elif path.endswith("/ls_booking_clients"):data=[dict(id="qa-client",name="QA Cliente",legacy_lines=[])]
        elif path.endswith("/ls_calendar_month"):data=[]
        elif path.endswith("/ls_catalog"):data=SERVICES
        elif path.endswith("/ls_content"):data=dict(about="Estúdio — conteúdo sintético de QA",portfolio=[])
        elif path.endswith("/ls_account"):data=dict(profile=PROFILE,bookings=[BOOKING],plans=[],receipts=[],favorites=[])
        elif path.endswith("/ls_slots"):data=[dict(start_time="08:00"),dict(start_time="10:30")]
        elif path.endswith("/ls_hold"):data=dict(id="qa-hold",status="held",expires_at="2099-01-01T00:00:00Z")
        elif path.endswith("/ls_confirm_hold") or path.endswith("/ls_book"):data=dict(id="qa-book",status="pending")
        elif path.endswith("/ls_release_hold"):data={"ok":True}
        elif path.endswith("/ls_admin_access"):data=dict(allowed=role["admin"],mfa_required=False)
        elif path.endswith("/ls_admin_read"):
            section=body.get("p_section")
            data={"hoje":dict(today_count=1,pending_count=0,customer_count=1,received_today=0,active_plans=0,low_stock=0,bookings=[BOOKING]),
                "agenda":dict(bookings=[BOOKING],exceptions=[]),
                "clientes":dict(customers=[dict(id="qa-client",**PROFILE)],bookings=[],plans=[]),
                "planos":dict(customers=[dict(id="qa-client",**PROFILE)],plans=[]),
                "financeiro":dict(received_total=0,expenses_total=0,receipts=[],bookings=[BOOKING],cash=None),
                "site":dict(content=dict(about="QA",faq="",contact=""),portfolio=[]),
                "configuracoes":dict(schedule={}),
                "materiais":dict(materials=[]),
                "auditoria":dict(audit=[])}.get(section,{})
        elif path.endswith("/ls_admin_action") or path.endswith("/ls_account_action"):data={"ok":True}
        else:status=404;data={"message":"Unexpected QA route "+path}
        r.fulfill(status=status,headers=headers,content_type="application/json",body=json.dumps(data))
    page.route("https://qa.supabase.co/**",serve)
def check_overflow(page,label):
    assert page.evaluate("document.documentElement.scrollWidth <= innerWidth + 1"),label+" overflow "+str(page.evaluate("Array.from(document.querySelectorAll(\"body *\")).filter(e=>e.getBoundingClientRect().right>innerWidth+1).slice(0,8).map(e=>[e.tagName,e.className?.baseVal||e.className,Math.round(e.getBoundingClientRect().right)])"))
def shot(page,name,inline=False):
    path=OUT/(name+".jpg")
    page.screenshot(path=str(path),type="jpeg",quality=65,full_page=True,animations="allow")
    if inline:
        # Compact viewport screenshot from synthetic QA only; no personal data.
        data=page.screenshot(type="jpeg",quality=45,full_page=False,animations="allow")
        print("QA_IMAGE "+name+" "+base64.b64encode(data).decode(),flush=True)
def run(browser_type,name):
    browser=browser_type.launch()
    page=browser.new_page(viewport={"width":390,"height":844},device_scale_factor=1)
    errors=[];page.on("pageerror",lambda e:errors.append(str(e)))
    role={"logged_in":False,"admin":False}
    install_fixture(page,role)
    page.goto(URL);expect(page.get_by_text("Molde F1",exact=True)).to_be_visible()
    for width in [320,360,390,414,430,768,1024,1440,1920]:
        page.set_viewport_size({"width":width,"height":844 if width<768 else 1000})
        for mode in ["light","dark"]:
            page.evaluate("(mode)=>{localStorage.setItem('luence.theme',mode);document.documentElement.dataset.theme=mode}",mode)
            check_overflow(page,f"{name} home {width} {mode}")
    page.set_viewport_size({"width":390,"height":844})
    page.evaluate("document.documentElement.dataset.theme='light'")
    before=page.locator(".silk").evaluate("(e)=>getComputedStyle(e).transform")
    page.wait_for_timeout(1500)
    after=page.locator(".silk").evaluate("(e)=>getComputedStyle(e).transform")
    assert before!=after,"Silk motion did not change"
    shot(page,name+"-public-light",True)
    page.evaluate("localStorage.setItem('luence.theme','dark')")
    page.reload();expect(page.locator("html")).to_have_attribute("data-theme","dark")
    expect(page.get_by_text("Molde F1",exact=True)).to_be_visible()
    shot(page,name+"-public-dark",True)
    page.emulate_media(reduced_motion="reduce")
    assert page.locator(".silk").evaluate("(e)=>getComputedStyle(e).animationName")=="none"
    page.emulate_media(reduced_motion="no-preference")
    page.locator('nav.public-nav a[href="#conta"]').click()
    expect(page.get_by_role("heading",name="Acesse sua conta")).to_be_visible()
    page.get_by_label("E-mail",exact=True).fill("qa@example.invalid")
    page.get_by_label("Senha",exact=True).fill("Qa12345!")
    page.get_by_role("button",name="Entrar",exact=True).first.click()
    expect(page.get_by_role("heading",name="Olá, Cliente QA")).to_be_visible()
    assert page.locator(".appointment-detail").count()==1
    expect(page.locator(".appointment-detail")).to_contain_text("Confirmado")
    shot(page,name+"-account",True)
    for route in ["planos","agendamentos","historico","pagamentos","perfil","favoritos"]:
        page.goto(URL+"#conta/"+route)
        expect(page.locator("main h1")).to_be_visible()
        check_overflow(page,f"{name} account {route}")
    page.goto(URL+"#agendar")
    expect(page.locator("#booking-service option")).to_have_count(4)
    page.locator("#booking-service").select_option("molde-f1")
    page.locator("#intake-reconfirmed").check()
    expect(page.get_by_role("button",name="08:00",exact=True)).to_be_visible()
    page.get_by_role("button",name="08:00",exact=True).click()
    expect(page.locator("#review")).to_contain_text("Molde F1")
    shot(page,name+"-booking")
    page.goto(URL+"admin3.html")
    expect(page.get_by_text("Esta conta não possui acesso administrativo.")).to_be_visible()
    assert page.locator("#admin-nav").is_hidden()
    role["admin"]=True;page.reload()
    expect(page.get_by_role("heading",name="Hoje",exact=True)).to_be_visible()
    assert page.locator(".metrics").evaluate("(e)=>getComputedStyle(e).gridTemplateColumns.split(' ').length")==2
    shot(page,name+"-admin-mobile",True)
    for section in ["agenda","clientes","planos","financeiro","site","configuracoes","materiais","auditoria","mais"]:
        page.goto(URL+"admin3.html#"+section)
        expect(page.locator("main h1")).to_be_visible()
        expect(page.locator("#admin-nav")).to_be_visible()
        check_overflow(page,f"{name} admin {section}")
        shot(page,name+"-admin-"+section)
    page.set_viewport_size({"width":1440,"height":1000})
    page.goto(URL+"admin3.html#hoje")
    expect(page.get_by_role("heading",name="Hoje",exact=True)).to_be_visible()
    check_overflow(page,name+" admin desktop")
    shot(page,name+"-admin-desktop",True)
    assert not errors,errors
    browser.close()
    print("BROWSER UI PASS "+name,flush=True)
with sync_playwright() as p:
    run(p.chromium,"chromium")
    run(p.webkit,"webkit")
