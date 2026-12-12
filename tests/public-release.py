"""Public visibility and availability-safety smoke; NOT complete-product acceptance."""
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
  expect(page.locator(".service-card .promo-label")).to_have_count(4)
  expect(page.locator(".service-card .included")).to_have_count(3)
  assert "Nail Atelier" not in page.title() and "Nail atelier" not in page.locator("body").inner_text()
  expect(page.locator(".hero-main")).to_be_visible()
  expect(page.locator(".hero-detail")).to_be_visible()
  page.locator(".brand-logo:visible").first.evaluate("(e)=>e.decode()")
  assert page.locator(".brand-logo:visible").first.evaluate("(e)=>e.complete && e.naturalWidth>0")
  page.locator(".hero-main").evaluate("(e)=>e.decode()")
  page.locator(".hero-detail").evaluate("(e)=>e.decode()")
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
  canvas=page.locator(".silk-canvas")
  if canvas.get_attribute("data-webgl")=="active":
   assert int(canvas.get_attribute("data-vertices"))>1000
   f=int(canvas.get_attribute("data-frame"));rot=canvas.get_attribute("data-rotation");page.wait_for_timeout(1600)
   assert int(canvas.get_attribute("data-frame"))>f and canvas.get_attribute("data-rotation")!=rot
   print("REAL WEBGL SILK PASS "+name,flush=True)
  else: print("WEBGL UNAVAILABLE: SVG fallback only "+name,flush=True)
  before=page.locator(".silk").evaluate("(e)=>getComputedStyle(e).transform");page.wait_for_timeout(1600)
  after=page.locator(".silk").evaluate("(e)=>getComputedStyle(e).transform");assert before!=after
  page.emulate_media(reduced_motion="reduce");assert page.locator(".silk").evaluate("(e)=>getComputedStyle(e).animationName")=="none"
  page.emulate_media(reduced_motion="no-preference")
  page.goto(URL+"#portfolio");expect(page.locator(".look").first).to_be_visible()
  for img in page.locator(".look img").all():
   img.evaluate("(e)=>{e.loading=\"eager\";return e.decode()}")
   box=img.bounding_box();assert box and 140<=box["height"]<=320,box
  for t in [0,1,3,8]:
   if t:page.wait_for_timeout((t-prev)*1000)
   page.screenshot(path=str(OUT/(name+"-gallery-motion-"+str(t)+".jpg")),type="jpeg",quality=75)
   prev=t
  page.get_by_role("button",name="Delicado",exact=True).click();expect(page.locator(".look").first).to_be_visible()
  page.get_by_role("button",name="Todos",exact=True).click();expect(page.locator(".look").first).to_be_visible()
  page.locator("[data-lightbox]").first.click();expect(page.locator("dialog")).to_be_visible()
  page.get_by_role("button",name="Próxima imagem").click();expect(page.locator("dialog h2")).to_be_visible()
  page.get_by_role("button",name="Fechar",exact=True).click()
  page.locator("[data-favorite]").first.click();expect(page.locator("[data-favorite]").first).to_have_attribute("aria-pressed","true")
  page.reload();expect(page.locator("[data-favorite]").first).to_have_attribute("aria-pressed","true")
  page.get_by_role("button",name="Explorar formas em 3D").click();expect(page.locator("#style-form")).to_be_visible()
  page.locator("[name=shape]").select_option("quadrada");page.locator("[name=finish]").select_option("brilho")
  panel=page.locator("#atelier-controls");expect(panel).to_have_attribute("data-viewer-state",__import__("re").compile("^(webgl|fallback)$"))
  viewer=page.locator("#shape-canvas")
  if panel.get_attribute("data-viewer-state")=="webgl":
   expect(viewer).to_have_attribute("data-webgl","active")
   expect(viewer).to_have_attribute("data-shape","quadrada");expect(viewer).to_have_attribute("data-finish","brilho")
   rot=viewer.get_attribute("data-rotation");page.get_by_role("button",name="Girar à direita").click();assert viewer.get_attribute("data-rotation")!=rot
   for shape in ["quadrada","oval","amendoada"]:
    page.locator("[name=shape]").select_option(shape);expect(viewer).to_have_attribute("data-shape",shape)
    page.screenshot(path=str(OUT/(name+"-shape-"+shape+".jpg")),type="jpeg",quality=80)
   page.locator("[name=shape]").select_option("quadrada")
   print("REAL WEBGL NAIL PASS "+name,flush=True)
  else:expect(page.locator(".shape-fallback")).to_be_visible()
  page.screenshot(path=str(OUT/(name+"-explore-formatos.jpg")),type="jpeg",quality=80,full_page=True)
  page.get_by_role("button",name="Usar como referência").click();expect(page.get_by_text("Preferências: quadrada · brilho")).to_be_visible()
  page.goto(URL+"#agendar");expect(page.get_by_text("A agenda online ainda não está disponível.",exact=False)).to_be_visible()
  page.goto(URL+"#conta");expect(page.get_by_role("heading",name="Acesse sua conta")).to_be_visible();assert page.locator("input[type=password]").count()==1;expect(page.get_by_text("Novos cadastros: validação de e-mail pendente.")).to_be_visible()
  page.goto(URL+"admin3.html");expect(page.get_by_role("heading",name="Administração")).to_be_visible();assert page.locator("#admin-nav").is_hidden()
  page.goto(URL+"membership.html");expect(page.get_by_role("heading",name="Acesse sua conta")).to_be_visible()
  assert not errors,errors
  browser.close();print("PUBLIC VISIBILITY / SAFETY PASS "+name,flush=True)
