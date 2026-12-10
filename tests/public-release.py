"""Actual public site, unmodified configuration, without synthetic API responses."""
from playwright.sync_api import sync_playwright,expect
import os, pathlib, base64
URL=os.environ.get("LUENCE_TEST_URL","http://127.0.0.1:8000/luence_space/")
OUT=pathlib.Path("test-results");OUT.mkdir(exist_ok=True)
with sync_playwright() as p:
 for name,engine in [("chromium",p.chromium),("webkit",p.webkit)]:
  browser=engine.launch()
  page=browser.new_page(viewport={"width":390,"height":844})
  errors=[];page.on("pageerror",lambda e:errors.append(str(e)))
  r=page.goto(URL,wait_until="domcontentloaded");assert r.status==200
  expect(page.get_by_role("heading",name="Detalhes que fazem a diferença.")).to_be_visible()
  for n in ["Alongamento","Molde F1","Blindagem","Banho de gel"]:expect(page.get_by_role("heading",name=n,exact=True)).to_be_visible()
  expect(page.locator(".service-card")).to_have_count(4)
  for width in [320,360,390,414,430,768,1024,1440,1920]:
   page.set_viewport_size({"width":width,"height":844 if width<768 else 1000})
   for mode in ["light","dark"]:
    page.evaluate("(mode)=>{localStorage.setItem('luence.theme',mode);document.documentElement.dataset.theme=mode}",mode)
    assert page.evaluate("document.documentElement.scrollWidth<=innerWidth+1"),(name,width,mode)
  for width in [390,1440]:
   page.set_viewport_size({"width":width,"height":844 if width==390 else 1000})
   for mode in ["light","dark"]:
    page.evaluate("(mode)=>{document.documentElement.dataset.theme=mode}",mode)
    fn=f"{name}-{width}-{mode}"
    page.screenshot(path=str(OUT/(fn+".jpg")),full_page=True,type="jpeg",quality=75)
    print("QA_IMAGE "+fn+" "+base64.b64encode(page.screenshot(type="jpeg",quality=40)).decode(),flush=True)
  before=page.locator(".silk").evaluate("(e)=>getComputedStyle(e).transform");page.wait_for_timeout(1600)
  after=page.locator(".silk").evaluate("(e)=>getComputedStyle(e).transform");assert before!=after
  page.emulate_media(reduced_motion="reduce");assert page.locator(".silk").evaluate("(e)=>getComputedStyle(e).animationName")=="none"
  page.goto(URL+"#agendar");expect(page.get_by_text("A agenda online ainda não está disponível.",exact=False)).to_be_visible()
  page.goto(URL+"#conta");expect(page.get_by_role("heading",name="Conta Luence")).to_be_visible();assert page.locator("input[type=password]").count()==0
  page.goto(URL+"admin3.html");expect(page.get_by_role("heading",name="Administração")).to_be_visible();assert page.locator("#admin-nav").is_hidden()
  page.goto(URL+"membership.html");expect(page.get_by_role("heading",name="Conta Luence")).to_be_visible()
  assert not errors,errors
  browser.close();print("PUBLIC RELEASE PASS "+name,flush=True)
