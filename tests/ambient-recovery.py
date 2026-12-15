"""Actual composed background, lifecycle fault injection and accessibility. No accelerated clock."""
import os, pathlib, io, json, itertools, math
from PIL import Image, ImageChops
from playwright.sync_api import sync_playwright, expect
URL=os.environ.get("LUENCE_TEST_URL","http://127.0.0.1:8000/luence_space/")
OUT=pathlib.Path("test-results/ambient-recovery");OUT.mkdir(parents=True,exist_ok=True)
MASK="""()=>{const pts=[];for(let y=90;y<innerHeight-80;y+=4)for(let x=4;x<innerWidth-4;x+=4){const e=document.elementFromPoint(x,y);if(e&&['BODY','MAIN','SECTION','DIV'].includes(e.tagName)&&!e.closest('.look,.card,.atelier-panel,.section-head,.look-filters,.public-header,.public-nav,footer,.hero-photos')){const s=getComputedStyle(e);if(s.backgroundColor==='rgba(0, 0, 0, 0)'||e===document.body||e.id==='content')pts.push([x,y])}}return pts}"""
def evidence(page,label,moving=True):
 layer=page.locator(".ambient-silk");fold=layer.locator(".ambient-fold")
 expect(layer).to_be_visible()
 props=layer.evaluate("""e=>{const s=getComputedStyle(e),main=getComputedStyle(document.querySelector('main')),f=getComputedStyle(e.querySelector('.ambient-fold'));return {position:s.position,opacity:Number(s.opacity),z:Number(s.zIndex),mainZ:Number(main.zIndex),size:[e.clientWidth,e.clientHeight],animation:f.animationName,play:f.animationPlayState,state:e.dataset.motionState,mode:e.dataset.motionMode||'css'}}""")
 assert props["position"]=="fixed" and props["opacity"]>=.24 and props["z"]<props["mainZ"] and props["size"]==[page.viewport_size["width"],page.viewport_size["height"]],(label,props)
 if moving:assert props["state"] in ("css","svg-fallback") and (props["mode"]=="svg" or (props["animation"] in ("ambient-fold","ambient-fold-recovery") and props["play"]=="running")),(label,props)
 else:assert props["animation"]=="none" and props["state"]=="reduced",props
 pts=page.evaluate(MASK);assert len(pts)>=1000,(label,len(pts))
 images=[]
 for i in range(3):
  if i:page.wait_for_timeout(1900)
  images.append(Image.open(io.BytesIO(page.screenshot(path=str(OUT/(label+f"-{i}.png")),animations="allow"))).convert("RGB"))
 best=0;tiles=0
 for a,b in itertools.combinations(images,2):
  d=ImageChops.difference(a,b)
  changed=[(x,y) for x,y in pts if max(d.getpixel((x,y)))>=7]
  spread=len({(x//max(1,a.width//5),y//max(1,a.height//5)) for x,y in changed})
  if len(changed)>best:best=len(changed);tiles=spread
 # Require both absolute and proportional meaningful coverage and spatial spread.
 if moving:assert best>=max(80,math.ceil(len(pts)*.035)) and tiles>=3,(label,best,len(pts),tiles,props)
 else:assert best<=max(8,math.ceil(len(pts)*.005)),(label,best,len(pts))
 print("AMBIENT_EVIDENCE "+json.dumps({"label":label,"sample":len(pts),"changed":best,"tiles":tiles,**props}),flush=True)
def ready(page):
 expect(page.locator(".look").first).to_be_visible()
 page.evaluate("document.fonts.ready")
 for im in page.locator(".look img").all():im.evaluate("e=>{e.loading='eager';return e.decode()}")
 page.wait_for_timeout(800)
with sync_playwright() as p:
 for name in ("chromium","webkit","firefox"):
  browser=getattr(p,name).launch()
  for width in (390,1440):
   context=browser.new_context(viewport={"width":width,"height":844 if width==390 else 1000})
   page=context.new_page()
   errors=[];page.on("pageerror",lambda e:errors.append(str(e)))
   page.goto(URL+"#portfolio",wait_until="domcontentloaded");ready(page)
   for theme in ("light","dark"):
    page.evaluate("(t)=>{localStorage.setItem('luence.theme',t);document.documentElement.dataset.theme=t}",theme)
    label=f"{name}-{width}-{theme}"
    evidence(page,label+"-initial")
    # Cancel actual CSS animation instance, verify replacement rather than play() on same instance.
    page.evaluate("""()=>{const f=document.querySelector('.ambient-fold');window.__cancelled=f.getAnimations().find(a=>a.animationName?.startsWith('ambient-fold'));if(!window.__cancelled)throw Error('No CSS animation to cancel');window.__cancelled.cancel()}""")
    page.wait_for_function("""()=>{const a=document.querySelector('.ambient-fold').getAnimations().find(a=>a.animationName?.startsWith('ambient-fold'));return a&&a!==window.__cancelled&&a.playState==='running'}""",timeout=12000)
    evidence(page,label+"-cancel")
    # CSS animation declaration deliberately removed. Controller must reconstruct it.
    page.locator(".ambient-fold").evaluate("e=>e.style.animation='none'")
    page.wait_for_function("()=>getComputedStyle(document.querySelector('.ambient-fold')).animationName!=='none'",timeout=12000)
    evidence(page,label+"-removed")
   page.emulate_media(reduced_motion="reduce");page.wait_for_timeout(300)
   evidence(page,f"{name}-{width}-reduced",False)
   page.emulate_media(reduced_motion="no-preference");page.wait_for_timeout(400)
   evidence(page,f"{name}-{width}-restored-preference")
   # A real second page + foreground return; actual OS suspension/minimization not claimed.
   other=context.new_page();other.goto("about:blank");other.bring_to_front();other.wait_for_timeout(2000);page.bring_to_front();other.close()
   evidence(page,f"{name}-{width}-tab-return")
   page.goto(URL+"#servicos");page.go_back();ready(page);page.go_forward();page.go_back();ready(page)
   evidence(page,f"{name}-{width}-history")
   page.reload(wait_until="domcontentloaded");ready(page)
   evidence(page,f"{name}-{width}-reload")
   # A genuinely lost WebGL context in the viewer, when supported, cannot affect the background.
   page.get_by_role("button",name="Explorar formas em 3D").click()
   expect(page.locator("#style-form")).to_be_visible()
   page.wait_for_timeout(700)
   lost=page.locator("#shape-canvas").evaluate("""e=>{const g=e.getContext('webgl');const x=g?.getExtension('WEBGL_lose_context');if(!x)return false;x.loseContext();return true}""")
   if lost:expect(page.locator("#shape-canvas")).not_to_have_attribute("data-webgl","active")
   page.get_by_role("button",name="Explorar formas em 3D").click()
   expect(page.locator("#style-form")).to_have_count(0)
   page.evaluate("window.scrollTo({top:0,behavior:'instant'})")
   evidence(page,f"{name}-{width}-viewer-"+("context-lost" if lost else "webgl-unavailable"))
   assert not errors,errors
   context.close()
  browser.close()
