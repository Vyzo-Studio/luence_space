"""Rendered public-only editorial cleanup, including static fallback. No customer data or writes."""
import os,pathlib,base64,re
from playwright.sync_api import sync_playwright,expect
URL=os.environ.get("LUENCE_TEST_URL","http://127.0.0.1:8000/luence_space/")
OUT=pathlib.Path("test-results/visual-cleanup");OUT.mkdir(parents=True,exist_ok=True)
def clean(page):
 expect(page.locator("#content .eyebrow,#content .service-number,#content .photo-index,#content .section-aside,#content .professional-kicker,#content .atelier-emblem,#content .hero-note")).to_have_count(0)
 assert page.evaluate("document.documentElement.scrollWidth<=innerWidth+1")
 for el in page.locator("main img").all():assert el.get_attribute("alt"),"Image alternative missing"
 if page.locator(".process li").count():
  assert page.locator(".process li").first.evaluate("e=>getComputedStyle(e,'::before').content")=="none"
def services(page):
 expect(page.locator(".service-card")).to_have_count(4)
 for name,price in [("Molde F1","85,00"),("Blindagem","75,00"),("Banho de gel","75,00")]:
  card=page.locator(".service-card").filter(has=page.get_by_role("heading",name=name,exact=True))
  expect(card).to_have_count(1);expect(card.locator(".price")).to_contain_text(price)
  expect(card.locator(".promo-label")).to_contain_text("Valor promocional")
 expect(page.locator(".service-card .included")).to_have_count(3)
def evidence(page,label):
 for section in page.locator("main section").all():
  section.scroll_into_view_if_needed()
  for im in section.locator("img").all():
   assert im.evaluate("async e=>{await e.decode();return e.naturalWidth>0}")
 page.evaluate("window.scrollTo({top:0,behavior:'instant'})");page.wait_for_timeout(1500)
 page.wait_for_function("()=>!document.querySelector('[data-reveal-state=active]')")
 page.screenshot(path=str(OUT/(label+"-full.jpg")),full_page=True,type="jpeg",quality=80)
 for selector,part in [(".signature-hero","hero"),(".services-section","services"),(".lookbook-section","portfolio"),("#profissional","professional"),(".process","process")]:
  el=page.locator(selector)
  if el.count():
   el.scroll_into_view_if_needed()
   page.wait_for_timeout(1250)
   page.wait_for_function("()=>!document.querySelector('[data-reveal-state=active]')")
   image=el.screenshot(path=str(OUT/(label+"-"+part+".jpg")),type="jpeg",quality=65)
   if part in ("services","professional") and label.startswith("chromium"):
    print("QA_CLEANUP_IMAGE "+label+"-"+part+" "+base64.b64encode(image).decode(),flush=True)
with sync_playwright() as p:
 for name,engine in [("chromium",p.chromium),("webkit",p.webkit)]:
  browser=engine.launch()
  page=browser.new_page(viewport={"width":390,"height":844})
  errors=[];page.on("pageerror",lambda e:errors.append(str(e)))
  page.goto(URL,wait_until="domcontentloaded")
  expect(page.locator(".signature-hero")).to_be_visible()
  expect(page.locator(".look").first).to_be_visible()
  expect(page.get_by_role("heading",name="Larissa Luenda",level=2)).to_be_visible()
  for width in (320,390,768,1024,1440,1920):
   page.set_viewport_size({"width":width,"height":844 if width<1024 else 1000})
   for mode in ("light","dark"):
    page.evaluate("(m)=>{localStorage.setItem('luence.theme',m);document.documentElement.dataset.theme=m}",mode)
    clean(page);services(page)
    expect(page.locator("#profissional img")).to_have_count(3)
    expect(page.locator(".look-category").first).not_to_be_empty()
    if width in (390,768,1440):evidence(page,f"{name}-{width}-{mode}")
    print("CLEANUP_PASS",name,width,mode,page.evaluate("document.documentElement.scrollHeight"),flush=True)
  page.goto(URL+"#servicos");expect(page.locator(".services-section")).to_be_visible();clean(page);services(page)
  expect(page.locator(".format-card")).to_have_count(0);clean(page)
  page.goto(URL+"#portfolio");expect(page.locator(".look-filters")).to_be_visible();clean(page);page.goto(URL+"#formatos");expect(page.locator(".format-card")).to_have_count(8)
  expect(page.locator(".look-category").first).not_to_be_empty()
  page.locator(".photo-button").first.click();dialog=page.locator(".look-dialog");expect(dialog).to_be_visible()
  expect(dialog.locator(".eyebrow")).to_have_count(0);expect(dialog.locator("h2")).to_be_visible()
  assert dialog.locator(".look-description").count()==0 or dialog.locator(".look-description").inner_text().strip().lower()!=dialog.locator("h2").inner_text().strip().lower()
  dialog.get_by_role("button",name="Próxima imagem").click();expect(dialog.locator("h2")).to_be_visible();dialog.get_by_role("button",name="Fechar").click()
  page.goto(URL+"#conta");expect(page.get_by_role("heading",name="Acesse sua conta")).to_be_visible();clean(page)
  page.goto(URL+"#agendar");expect(page.get_by_role("heading",name="Acesse sua conta")).to_be_visible();clean(page)
  page.goto(URL+"#privacidade");expect(page.get_by_role("heading",name="Privacidade e seus dados")).to_be_visible();clean(page)
  assert not errors,errors
  page.close()
  static=browser.new_page(viewport={"width":390,"height":844})
  static.route("**/src/public.mjs*",lambda route:route.abort())
  static.goto(URL,wait_until="domcontentloaded")
  expect(static.get_by_role("heading",name="Detalhes que fazem a diferença.")).to_be_visible();clean(static);services(static)
  expect(static.get_by_role("heading",name="Larissa Luenda",level=2)).to_be_visible()
  print("STATIC_FALLBACK_PASS",name,flush=True);browser.close()
