"""Real viewport entrance/reveal evidence; no accelerated clocks or background changes."""
import os,pathlib,json,base64
from playwright.sync_api import sync_playwright,expect
URL=os.environ.get("LUENCE_TEST_URL","http://127.0.0.1:8000/luence_space/")
OUT=pathlib.Path("test-results/scroll-reveal");OUT.mkdir(parents=True,exist_ok=True)
TRACK="""(()=>{const original=Element.prototype.animate;window.__revealLog=[];window.__professionalFrames=[];Element.prototype.animate=function(frames,opts){const a=original.call(this,frames,opts);if(opts&&opts.duration===840&&opts.easing==='cubic-bezier(0.22, 1, 0.36, 1)'){window.__revealLog.push({el:this,frames,delay:opts.delay,active:document.querySelectorAll('[data-reveal-state=active]').length}); if(this.matches('.professional-name')){const el=this;let framesSeen=0;function sample(){const s=getComputedStyle(el);if(el.isConnected&&el.dataset.revealState==='active'&&Number(s.opacity)<.98&&s.filter!=='none'){window.__professionalFrames.push({opacity:Number(s.opacity),filter:s.filter,translate:s.translate,state:el.dataset.revealState});return}if(++framesSeen<120&&a.playState!=='finished'&&a.playState!=='idle')requestAnimationFrame(sample)}requestAnimationFrame(sample)} }return a}})()"""
def settle(page):
 page.wait_for_timeout(1300)
 page.wait_for_function("()=>!document.querySelector('[data-reveal-state=active]')",timeout=5000)
def sharp(page,selector):
 assert page.locator(selector).evaluate_all("""els=>els.every(e=>{const s=getComputedStyle(e);return s.filter==='none'&&Number(s.opacity)===1&&(s.translate==='none'||s.translate==='0px')})"""),selector
def capture(page,label,early=False):
 image=page.screenshot(path=str(OUT/(label+".jpg")),type="jpeg",quality=83,animations="allow")
 if label.startswith("chromium-390-light") or label.startswith("webkit-1440-dark"):
  print("QA_REVEAL_IMAGE "+label+" "+base64.b64encode(image).decode(),flush=True)
def visit(page,selector):
 el=page.locator(selector).first
 expect(el).to_be_visible()
 el.scroll_into_view_if_needed()
 settle(page)
 sharp(page,selector)
with sync_playwright() as p:
 for name in ([os.environ["REVEAL_ENGINE"]] if "REVEAL_ENGINE" in os.environ else ["chromium","webkit"]):
  browser=getattr(p,name).launch()
  for width in ([int(os.environ["REVEAL_WIDTH"])] if "REVEAL_WIDTH" in os.environ else [390,768,1440]):
   for theme in ("light","dark"):
    ctx=browser.new_context(viewport={"width":width,"height":844 if width<1024 else 1000},reduced_motion="no-preference")
    page=ctx.new_page();page.add_init_script(TRACK);page.add_init_script("localStorage.setItem('luence.theme',"+json.dumps(theme)+")")
    errors=[];page.on("pageerror",lambda e:errors.append(str(e)))
    page.goto(URL,wait_until="domcontentloaded")
    expect(page.locator(".signature-hero")).to_be_visible()
    expect(page.locator(".look").first).to_be_visible()
    settle(page)
    label=f"{name}-{width}-{theme}"
    target=page.locator(".professional-name")
    assert target.get_attribute("data-reveal-state") is None,("early professional reveal",label)
    # Bring the actual professional title into view without a synthetic event.
    target.evaluate("e=>window.scrollTo({top:e.getBoundingClientRect().top+scrollY-innerHeight*.45,behavior:'instant'})")
    try:
     page.wait_for_function("()=>__professionalFrames.length>0",timeout=4000,polling="raf")
    except Exception:
     print("REVEAL_DIAGNOSTIC",label,page.evaluate("""()=>__revealLog.slice(-24).map(x=>({tag:x.el.tagName,cls:x.el.className,filter:x.frames[0].filter,delay:x.delay,connected:x.el.isConnected,state:x.el.dataset.revealState}))"""),flush=True)
     raise
    early=page.evaluate("()=>__professionalFrames[0]")
    assert early["state"]=="active" and early["opacity"]<.98 and early["filter"]!="none"
    # Capture a during image only if still animating; recorded in-page computed styles are the evidence.
    if target.get_attribute("data-reveal-state")=="active":capture(page,label+"-during",True)
    settle(page)
    expect(target).to_have_attribute("data-reveal-state","done")
    sharp(page,".professional-name")
    capture(page,label+"-sharp")
    for sel in (".services-section h2",".service-card .price",".service-card .included",".lookbook-section h2",".look .photo-button img",".professional-gallery img",".professional-bio",".process li strong",".booking-banner h2",".faq h2"):
     # Exercise actual scrolling and all matching editorial elements.
     for el in page.locator(sel).all():el.scroll_into_view_if_needed()
     settle(page);sharp(page,sel)
    # Expand FAQ: answer animates, summary remains usable and sharp.
    summary=page.locator(".faq summary").first;summary.click()
    settle(page);sharp(page,".faq summary,.faq details[open] > p")
    assert page.locator("nav [data-reveal-state],form [data-reveal-state],dialog [data-reveal-state],canvas[data-reveal-state],.ambient-silk [data-reveal-state],.service-card button[data-reveal-state]").count()==0
    old=page.evaluate("window.__revealLog.filter(x=>x.el===document.querySelector('.professional-name')).length")
    page.evaluate("window.scrollTo(0,0)");page.wait_for_timeout(50)
    page.evaluate("window.scrollTo(0,document.documentElement.scrollHeight)");page.wait_for_timeout(50)
    target.scroll_into_view_if_needed();settle(page)
    assert page.evaluate("window.__revealLog.filter(x=>x.el===document.querySelector('.professional-name')).length")==old
    sharp(page,"[data-reveal-state=done]")
    stats=page.evaluate("""()=>({total:__revealLog.length,blur:__revealLog.filter(x=>x.frames[0].filter==='blur(7px)').length,delays:[...new Set(__revealLog.map(x=>x.delay))],peak:Math.max(0,...__revealLog.map(x=>x.active+1))})""")
    assert stats["blur"]>=3 and any(d>=90 for d in stats["delays"]) and stats["peak"]<=(12 if width<=760 else 18),(label,stats)
    assert page.evaluate("document.documentElement.scrollWidth<=innerWidth+1")
    # Dynamic portfolio filters, dialog and account controls remain unaffected.
    page.goto(URL+"#portfolio");expect(page.locator(".look").first).to_be_visible()
    page.get_by_role("button",name="Delicado",exact=True).click();settle(page)
    page.locator(".photo-button").first.click();expect(page.locator("dialog")).to_be_visible()
    assert page.locator("dialog [data-reveal-state]").count()==0
    page.get_by_role("button",name="Fechar",exact=True).click()
    page.goto(URL+"#conta");expect(page.locator("input[type=password]")).to_be_visible()
    assert page.locator("form [data-reveal-state]").count()==0
    page.go_back();expect(page.locator(".look").first).to_be_visible();settle(page)
    page.reload(wait_until="domcontentloaded");expect(page.locator(".look").first).to_be_visible();settle(page)
    sharp(page,"[data-reveal-state=done]")
    assert not errors,errors
    print("SCROLL_REVEAL_PASS "+label+" "+json.dumps({"early":early,**stats}),flush=True)
    ctx.close()
  # Accessibility and failure paths, once per engine in the CI matrix.
  if os.environ.get("REVEAL_WIDTH") not in (None,"390"):
   browser.close()
   continue
  ctx=browser.new_context(viewport={"width":390,"height":844},reduced_motion="reduce")
  page=ctx.new_page();page.add_init_script(TRACK);page.goto(URL,wait_until="domcontentloaded")
  expect(page.locator(".signature-hero")).to_be_visible()
  page.locator(".professional-name").scroll_into_view_if_needed();settle(page)
  assert page.evaluate("window.__revealLog.length")==0
  sharp(page,".professional-name,.service-card .price,.look-caption h3")
  page.emulate_media(reduced_motion="no-preference")
  page.goto(URL+"#portfolio");expect(page.locator(".look").first).to_be_visible()
  page.emulate_media(reduced_motion="reduce");settle(page);sharp(page,".look-caption h3,.look img")
  ctx.close()
  ctx=browser.new_context(viewport={"width":390,"height":844})
  page=ctx.new_page();page.add_init_script("Object.defineProperty(window,'IntersectionObserver',{value:undefined,configurable:true})")
  page.goto(URL,wait_until="domcontentloaded");expect(page.locator(".signature-hero")).to_be_visible()
  page.locator(".professional-name").scroll_into_view_if_needed();sharp(page,".professional-name,.service-card .price")
  assert page.locator("[data-reveal-state=active]").count()==0
  ctx.close()
  ctx=browser.new_context(viewport={"width":390,"height":844})
  page=ctx.new_page();page.add_init_script("""(()=>{const original=Element.prototype.animate;Element.prototype.animate=function(f,o){if(o?.duration===840)throw Error('QA unavailable animation');return original.call(this,f,o)}})()""")
  page.goto(URL,wait_until="domcontentloaded");expect(page.locator(".signature-hero")).to_be_visible()
  page.locator(".professional-name").scroll_into_view_if_needed();settle(page);sharp(page,".professional-name,.service-card .price")
  ctx.close();browser.close()
  print("SCROLL_REVEAL_ACCESSIBILITY_FALLBACK_PASS "+name,flush=True)
