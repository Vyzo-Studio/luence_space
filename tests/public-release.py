"""Public visibility and availability-safety smoke; NOT complete-product acceptance."""
from playwright.sync_api import sync_playwright,expect
import os, pathlib, base64
URL=os.environ.get("LUENCE_TEST_URL","http://127.0.0.1:8000/luence_space/")
OUT=pathlib.Path("test-results");OUT.mkdir(exist_ok=True)
# Both CSS keyframes and direct SVG fallback affect screen-space geometry.
# Multiple samples avoid false failures at symmetric alternate-animation poses.
def assert_ambient_motion(page):
 layer=page.locator(".ambient-silk")
 expect(layer).to_be_visible()
 fold=layer.locator(".ambient-fold")
 samples=[]
 for i in range(8):
  sample=fold.evaluate("""e=>{const m=e.getScreenCTM();return m?[m.a,m.b,m.c,m.d,m.e,m.f]:null}""")
  assert sample is not None,"Ambient SVG has no screen-space geometry"
  samples.append(sample)
  if any(max(abs(a-b) for a,b in zip(sample,previous))>.25 for previous in samples[:-1]):return
  page.wait_for_timeout(650)
 raise AssertionError(("Ambient SVG remained stationary",samples,layer.get_attribute("data-motion-state"),layer.get_attribute("data-motion-mode")))
with sync_playwright() as p:
 for name,engine in [("chromium",p.chromium),("webkit",p.webkit)]:
  browser=engine.launch()
  page=browser.new_page(viewport={"width":390,"height":844})
  errors=[];page.on("pageerror",lambda e:errors.append(str(e)))
  r=page.goto(URL,wait_until="domcontentloaded");assert r.status==200
  # Real entry URLs must invalidate the prior UI cache without clearing login/storage.
  expect(page.locator('meta[name="luence-ui-revision"]')).to_have_attribute("content","phase02-reveal-20261217")
  expect(page.locator('script[type="module"]')).to_have_attribute("src","./src/public.mjs?v=phase02-reveal-20261217")
  expect(page.locator('link[rel="stylesheet"][href*="theme.css"]')).to_have_attribute("href","./src/theme.css?v=auth21-20261216")
  expect(page.get_by_role("heading",name="Detalhes que fazem a diferença.")).to_be_visible()
  for n in ["Molde F1","Blindagem","Banho de gel"]:expect(page.get_by_role("heading",name=n,exact=True)).to_be_visible()
  expect(page.locator(".service-card")).to_have_count(3)
  expect(page.locator(".service-card .promo-label")).to_have_count(3)
  expect(page.locator(".service-card .included")).to_have_count(2)
  assert page.get_by_role("heading",name="Alongamento",exact=True).count()==0
  expect(page.get_by_text("Preciso criar uma conta para agendar um atendimento?",exact=True)).to_be_visible()
  assert "Nail Atelier" not in page.title() and "Nail atelier" not in page.locator("body").inner_text()
  expect(page.locator(".hero-main")).to_be_visible()
  expect(page.locator(".hero-detail")).to_be_visible()
  # Original image is unusable; verify the actual temporary text identity instead.
  expect(page.locator("header .site-brand")).to_be_visible()
  expect(page.locator("header .brand-word")).to_have_text("LUENCE SPACENail Designer")
  assert page.locator("header .site-brand img").count()==0
  assert page.evaluate("async()=>{const i=new Image();i.src=document.querySelector('link[rel=icon]').href;await i.decode();return i.naturalWidth>0}")
  page.locator(".hero-main").evaluate("(e)=>e.decode()")
  page.locator(".hero-detail").evaluate("(e)=>e.decode()")
  for width in [320,360,390,414,430,768,1024,1440,1920]:
   page.set_viewport_size({"width":width,"height":844 if width<768 else 1000})
   for mode in ["light","dark"]:
    page.evaluate("(mode)=>{localStorage.setItem('luence.theme',mode);document.documentElement.dataset.theme=mode}",mode)
    assert page.evaluate("document.documentElement.scrollWidth<=innerWidth+1"),(name,width,mode)
    if mode=="light":assert page.evaluate("getComputedStyle(document.body).backgroundColor")=="rgb(255, 255, 255)"
  for width in [390,1440]:
   page.set_viewport_size({"width":width,"height":844 if width==390 else 1000})
   for mode in ["light","dark"]:
    page.evaluate("(mode)=>{document.documentElement.dataset.theme=mode}",mode)
    # Scroll through every section and decode actual image resources before full-page evidence.
    for section in page.locator("#content section").all():
     section.scroll_into_view_if_needed()
     for im in section.locator("img").all():
      assert im.evaluate("async e=>{await e.decode();return e.naturalWidth>0}")
    page.locator("footer").scroll_into_view_if_needed()
    page.evaluate("window.scrollTo({top:0,behavior:'instant'})")
    page.wait_for_timeout(650)
    assert page.locator("#profissional img").count()==3
    page.wait_for_function("()=>!document.querySelector('[data-reveal-state=active]')")
    assert page.evaluate("Array.from(document.querySelectorAll('[data-reveal-state=done]')).every(e=>getComputedStyle(e).filter==='none' && Number(getComputedStyle(e).opacity)===1)")
    print("HOME_HEIGHT",name,width,mode,page.evaluate("document.documentElement.scrollHeight"),flush=True)
    cookies=page.context.cookies()
    print("BROWSER_STORAGE",name,mode,{"cookies":[{"name":c["name"],"domain":c["domain"],"httpOnly":c["httpOnly"],"secure":c["secure"],"sameSite":c["sameSite"]} for c in cookies],"keys":page.evaluate("({local:Object.keys(localStorage),session:Object.keys(sessionStorage)})")},flush=True)
    fn=f"{name}-{width}-{mode}"
    page.screenshot(path=str(OUT/(fn+".jpg")),full_page=True,type="jpeg",quality=75)
    print("QA_IMAGE "+fn+" "+base64.b64encode(page.screenshot(type="jpeg",quality=40)).decode(),flush=True)
  # All five mobile destinations and active state, including portfolio.
  page.set_viewport_size({"width":320,"height":700})
  nav=page.locator("nav.public-nav")
  expect(nav.locator("a")).to_have_count(5)
  for label,route in [("Início","inicio"),("Serviços","servicos"),("Portfólio","portfolio"),("Agendar","agendar"),("Conta","conta")]:
   target=nav.get_by_role("link",name=label,exact=True)
   expect(target).to_be_visible()
   box=target.bounding_box();assert box and box["height"]>=44 and box["width"]>=44,(label,box)
   target.click()
   if route=="agendar":
    expect(page.get_by_role("heading",name="Acesse sua conta")).to_be_visible()
    expect(page.get_by_text("Seu agendamento",exact=True)).to_be_visible()
    assert page.evaluate("location.hash")=="#conta"
    continue
   expect(target).to_have_attribute("aria-current","page")
   assert page.evaluate("location.hash")==("#"+route)
  page.go_back();expect(nav.get_by_role("link",name="Portfólio",exact=True)).to_have_attribute("aria-current","page")
  page.go_forward();expect(nav.get_by_role("link",name="Conta",exact=True)).to_have_attribute("aria-current","page")
  nav.get_by_role("link",name="Início",exact=True).click()
  expect(page.locator("#profissional")).to_be_visible()
  # Scroll through the actual homepage, no profile route or modal.
  for width in [320,390,768,1440,1920]:
   page.set_viewport_size({"width":width,"height":844 if width<768 else 1000})
   for mode in ["light","dark"]:
    page.evaluate("(mode)=>{document.documentElement.dataset.theme=mode}",mode)
    section=page.locator("#profissional")
    expect(section).to_have_count(1)
    expect(section.get_by_role("heading",name="Larissa Luenda",exact=True,level=2)).to_be_visible()
    expect(section.locator(".professional-kicker")).to_have_count(0)
    expect(section.get_by_role("heading",name="Larissa Luenda",exact=True)).to_be_visible()
    expect(section.locator(".professional-role")).to_contain_text("Ceilândia, DF")
    expect(section.locator(".professional-bio")).to_contain_text("À frente da Luence Space")
    assert section.locator("img").count()==3
    assert section.evaluate("(e)=>!!(document.querySelector('.lookbook-section').compareDocumentPosition(e)&4) && !!(e.compareDocumentPosition(document.querySelector('.process'))&4)")
    assert page.get_by_role("heading",name="Sobre a Luence",exact=True).count()==0
    page.locator(".lookbook-section").scroll_into_view_if_needed()
    section.scroll_into_view_if_needed()
    for im in section.locator("img").all():
     assert im.evaluate("async e=>{e.loading='eager';await Promise.race([e.decode(),new Promise((_,reject)=>setTimeout(()=>reject(new Error('Portrait decode timeout')),10000))]);return e.naturalWidth===720 && e.naturalHeight===1080}")
    expect(section.locator(".professional-name")).to_have_attribute("data-reveal-state","done",timeout=4000)
    assert section.locator(".professional-name").evaluate("e=>getComputedStyle(e).filter==='none'&&Number(getComputedStyle(e).opacity)===1")
    assert page.evaluate("document.documentElement.scrollWidth<=innerWidth+1"),(name,width,mode)
    for el in [section,section.locator(".professional-gallery"),section.locator(".professional-copy")]:
     box=el.bounding_box();assert box and box["width"]<=width+1,(name,width,box)
    expect(section.get_by_role("link",name="Conheça os serviços")).to_have_attribute("href","#servicos")
    expect(section.get_by_role("link",name="Agendar atendimento")).to_have_attribute("href","#agendar")
    assert_ambient_motion(page)
    if width in [390,1440]:
     fn=f"{name}-professional-{width}-{mode}"
     section.screenshot(path=str(OUT/(fn+".jpg")),type="jpeg",quality=87)
     print("QA_IMAGE "+fn+" "+base64.b64encode(section.screenshot(type="jpeg",quality=48)).decode(),flush=True)
    print(f"PROFESSIONAL SCROLL PASS {name} {width} {mode}",flush=True)
    page.locator(".process").scroll_into_view_if_needed()
  page.evaluate("window.scrollTo({top:0,behavior:'instant'})")
  page.set_viewport_size({"width":1440,"height":1000})
  canvas=page.locator(".silk-canvas")
  if canvas.get_attribute("data-webgl")=="active":
   assert int(canvas.get_attribute("data-vertices"))>1000
   f=int(canvas.get_attribute("data-frame"));rot=canvas.get_attribute("data-rotation");page.wait_for_timeout(1600)
   assert int(canvas.get_attribute("data-frame"))>f and canvas.get_attribute("data-rotation")!=rot
   # Isolated browser context-loss cycle; check actual restored drawing.
   if not os.environ.get("LUENCE_TEST_URL") or "127.0.0.1" in URL:
    supported=canvas.evaluate("""e=>{const ext=e.getContext('webgl').getExtension('WEBGL_lose_context');if(!ext)return false;window.__qaLost=ext;ext.loseContext();return true}""")
    if supported:
     expect(canvas).not_to_have_attribute("data-webgl","active")
     canvas.evaluate("e=>window.__qaLost.restoreContext()")
     expect(canvas).to_have_attribute("data-webgl","active",timeout=15000)
     frame=canvas.get_attribute("data-frame");page.wait_for_timeout(800);assert canvas.get_attribute("data-frame")!=frame
     print("CONTEXT RESTORATION PASS "+name,flush=True)
    else:print("CONTEXT RESTORATION UNTESTED: extension unavailable "+name,flush=True)
   print("REAL WEBGL SILK PASS "+name,flush=True)
  else: print("WEBGL UNAVAILABLE: SVG fallback only "+name,flush=True)
  before=page.locator(".silk").evaluate("(e)=>getComputedStyle(e).transform");page.wait_for_timeout(1600)
  after=page.locator(".silk").evaluate("(e)=>getComputedStyle(e).transform");assert before!=after
  page.emulate_media(reduced_motion="reduce");assert page.locator(".silk").evaluate("(e)=>getComputedStyle(e).animationName")=="none"
  page.emulate_media(reduced_motion="no-preference")
  page.goto(URL+"#portfolio");expect(page.locator(".look").first).to_be_visible()
  for mode in ["light","dark"]:
   page.evaluate("(mode)=>{document.documentElement.dataset.theme=mode}",mode)
   for width in [390,1440]:
    page.set_viewport_size({"width":width,"height":844 if width==390 else 1000})
    frame0=page.screenshot(path=str(OUT/(f"{name}-ambient-{width}-{mode}-0.jpg")),type="jpeg",quality=80)
    assert_ambient_motion(page)
    page.wait_for_timeout(700)
    frame1=page.screenshot(path=str(OUT/(f"{name}-ambient-{width}-{mode}-1.jpg")),type="jpeg",quality=80)
    assert frame0!=frame1, (name,width,mode,"identical motion captures")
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
  page.goto(URL+"#agendar");expect(page.get_by_role("heading",name="Acesse sua conta")).to_be_visible();expect(page.get_by_text("Seu agendamento",exact=True)).to_be_visible();assert page.locator("#booking").count()==0
  page.goto(URL+"#conta");expect(page.get_by_role("heading",name="Acesse sua conta")).to_be_visible();assert page.locator("input[type=password]").count()==1;expect(page.get_by_role("link",name="Cadastre-se")).to_be_visible()
  page.goto(URL+"admin3.html");expect(page.get_by_role("heading",name="Administração")).to_be_visible();assert page.locator("#admin-nav").is_hidden();expect(page.locator("header .site-brand")).to_be_visible()
  page.goto(URL+"membership.html");expect(page.get_by_role("heading",name="Acesse sua conta")).to_be_visible()
  assert not errors,errors
  browser.close();print("PUBLIC VISIBILITY / SAFETY PASS "+name,flush=True)
