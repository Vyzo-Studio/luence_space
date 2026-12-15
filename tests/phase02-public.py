"""Actual hosted backend read-only and public UI; no simulated availability or credentials."""
import os,pathlib,base64
from playwright.sync_api import sync_playwright,expect
URL=os.environ.get("LUENCE_TEST_URL","http://127.0.0.1:8000/luence_space/")
OUT=pathlib.Path("test-results/phase02");OUT.mkdir(parents=True,exist_ok=True)
with sync_playwright() as p:
 for name in ("chromium","webkit"):
  browser=getattr(p,name).launch()
  page=browser.new_page(viewport={"width":390,"height":844})
  errors=[];page.on("pageerror",lambda e:errors.append(str(e)))
  for width in (320,390,430,768,1440):
   page.set_viewport_size({"width":width,"height":844})
   for theme in ("light","dark"):
    page.goto(URL,wait_until="domcontentloaded")
    page.evaluate("(m)=>{localStorage.setItem('luence.theme',m);document.documentElement.dataset.theme=m}",theme)
    service=page.locator(".service-card").filter(has=page.get_by_role("heading",name="Molde F1",exact=True))
    service.get_by_role("button").click()
    expect(page.get_by_role("heading",name="Acesse sua conta")).to_be_visible()
    expect(page.get_by_text("Serviço escolhido: Molde F1",exact=False)).to_be_visible()
    expect(page.get_by_text("Novos cadastros: validação de e-mail pendente.")).to_be_visible()
    expect(page.locator("#booking")).to_have_count(0)
    assert page.evaluate("document.documentElement.scrollWidth<=innerWidth+1")
    page.reload(wait_until="domcontentloaded");expect(page.get_by_text("Serviço escolhido: Molde F1",exact=False)).to_be_visible()
    assert page.evaluate("JSON.parse(sessionStorage.getItem('luence.booking.intent')).service")== "molde-f1"
    if width==390:
     im=page.screenshot(path=str(OUT/(name+"-"+theme+".jpg")),type="jpeg",quality=75)
     print("PHASE02_IMAGE "+name+"-"+theme+" "+base64.b64encode(im).decode(),flush=True)
    print("PHASE02_GUEST_PASS",name,width,theme,flush=True)
  page.goto(URL+"admin3.html");expect(page.get_by_role("heading",name="Administração")).to_be_visible();expect(page.locator("#admin-nav")).to_be_hidden()
  assert not errors,errors
  browser.close()
