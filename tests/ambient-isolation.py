"""Independent SVG fallback, frozen Chromium page, application/JS failure: actual visible pixels."""
import os, pathlib, io, json, itertools, math, time, base64
from PIL import Image, ImageChops
from playwright.sync_api import sync_playwright,expect
URL=os.environ.get("LUENCE_TEST_URL","http://127.0.0.1:8000/luence_space/")
OUT=pathlib.Path("test-results/ambient-isolation");OUT.mkdir(parents=True,exist_ok=True)
MASK="""()=>{const pts=[];for(let y=90;y<innerHeight-80;y+=4)for(let x=4;x<innerWidth-4;x+=4){const e=document.elementFromPoint(x,y);if(e&&['BODY','MAIN','SECTION','DIV'].includes(e.tagName)&&!e.closest('.look,.card,.atelier-panel,.section-head,.look-filters,.public-header,.public-nav,footer,.hero-photos')){const s=getComputedStyle(e);if(s.backgroundColor==='rgba(0, 0, 0, 0)'||e===document.body||e.id==='content')pts.push([x,y])}}return pts}"""
def capture(page,label):
 expect(page.locator(".ambient-silk")).to_be_visible()
 page.evaluate("document.fonts.ready")
 page.wait_for_timeout(800)
 pts=page.evaluate(MASK);assert len(pts)>=1000,(label,len(pts))
 frames=[]
 for i in range(3):
  if i:page.wait_for_timeout(1900)
  frames.append(Image.open(io.BytesIO(page.screenshot(path=str(OUT/(label+f"-{i}.png")),animations="allow"))).convert("RGB"))
 best=0;spread=0
 for a,b in itertools.combinations(frames,2):
  diff=ImageChops.difference(a,b)
  hits=[(x,y) for x,y in pts if max(diff.getpixel((x,y)))>=7]
  if len(hits)>best:best=len(hits);spread=len({(x//max(1,a.width//5),y//max(1,a.height//5)) for x,y in hits})
 assert best>=max(80,math.ceil(len(pts)*.035)) and spread>=3,(label,best,len(pts),spread)
 print("ISOLATED_AMBIENT_PASS "+json.dumps({"label":label,"sample":len(pts),"changed":best,"tiles":spread}),flush=True)
 for i,frame in [(0,frames[0]),(2,frames[2])]:
  b=io.BytesIO();frame.save(b,format="JPEG",quality=45)
  print("QA_MOTION_IMAGE "+label+"-"+str(i)+" "+base64.b64encode(b.getvalue()).decode(),flush=True)
def ready(page):
 expect(page.locator(".look").first).to_be_visible()
 for im in page.locator(".look img").all():im.evaluate("e=>{e.loading='eager';return e.decode()}")
 page.wait_for_timeout(800)
with sync_playwright() as p:
 for name in ("chromium","webkit","firefox"):
  browser=getattr(p,name).launch()
  ctx=browser.new_context(viewport={"width":390,"height":844})
  page=ctx.new_page();page.goto(URL+"#portfolio",wait_until="domcontentloaded");ready(page)
  # True stalled instance: animation rate is zero while CSS name remains present.
  page.evaluate("""()=>{const a=document.querySelector('.ambient-fold').getAnimations().find(a=>a.animationName?.startsWith('ambient-fold'));window.__stalled=a;a.playbackRate=0}""")
  page.wait_for_function("""()=>{const a=document.querySelector('.ambient-fold').getAnimations().find(a=>a.animationName?.startsWith('ambient-fold'));return a&&a!==window.__stalled&&a.playbackRate===1}""",timeout=15000)
  capture(page,name+"-stall-recovered")
  # Model a browser returning no CSS animation instance, not just a paused one.
  page.evaluate("""()=>{const e=document.querySelector('.ambient-fold');for(const a of e.getAnimations())a.cancel();Object.defineProperty(e,'getAnimations',{value:()=>[],configurable:true});e.style.animation='none'}""")
  expect(page.locator(".ambient-silk")).to_have_attribute("data-motion-mode","svg",timeout=15000)
  assert page.locator(".ambient-fold").evaluate("e=>getComputedStyle(e).animationName")=="none"
  capture(page,name+"-svg-fallback")
  page.emulate_media(reduced_motion="reduce");page.wait_for_timeout(300)
  assert page.locator(".ambient-fold").get_attribute("transform") is None
  expect(page.locator(".ambient-silk")).to_have_attribute("data-motion-state","reduced")
  page.emulate_media(reduced_motion="no-preference")
  page.reload(wait_until="domcontentloaded");ready(page)
  if name=="chromium":
   cdp=ctx.new_cdp_session(page)
   cdp.send("Page.setWebLifecycleState",{"state":"frozen"});time.sleep(3)
   cdp.send("Page.setWebLifecycleState",{"state":"active"});page.wait_for_timeout(500)
   capture(page,name+"-resource-resume")
  ctx.close()
  # Block the entire application module and all backend requests. The HTML and
  # independent ambient controller remain loaded, rather than a simulated page.
  ctx=browser.new_context(viewport={"width":390,"height":844})
  ctx.route("**/src/public.mjs*",lambda r:r.abort())
  ctx.route("**/*.supabase.co/**",lambda r:r.abort())
  page=ctx.new_page();page.goto(URL,wait_until="domcontentloaded")
  expect(page.locator(".ambient-silk")).to_have_attribute("data-motion-controller","v2")
  capture(page,name+"-app-blocked")
  ctx.close()
  # No JavaScript at all: native CSS must still animate the actual published SVG.
  ctx=browser.new_context(viewport={"width":390,"height":844},java_script_enabled=False)
  page=ctx.new_page();page.goto(URL,wait_until="domcontentloaded")
  assert page.locator(".ambient-silk").get_attribute("data-motion-controller") is None
  assert page.locator(".ambient-fold").evaluate("e=>getComputedStyle(e).animationName")=="ambient-fold"
  capture(page,name+"-css-only")
  ctx.close();browser.close()
