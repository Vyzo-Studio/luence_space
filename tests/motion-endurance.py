"""Actual elapsed 30-minute browser evidence; no fake/accelerated clock."""
import os, time, pathlib, io, json, math, itertools
from PIL import Image, ImageChops
from playwright.sync_api import sync_playwright, expect
OUT=pathlib.Path("test-results/endurance");OUT.mkdir(parents=True,exist_ok=True)
URL="http://127.0.0.1:8000/luence_space/"
engine=os.environ["QA_ENGINE"]
width=int(os.environ["QA_WIDTH"])
theme=os.environ["QA_THEME"]
with sync_playwright() as p:
 browser=getattr(p,engine).launch()
 page=browser.new_page(viewport={"width":width,"height":844 if width<768 else 1000}, )
 page.add_init_script("localStorage.setItem('luence.theme',"+json.dumps(theme)+")")
 errors=[];page.on("pageerror",lambda e:errors.append(str(e)))
 page.goto(URL+"#portfolio",wait_until="domcontentloaded")
 expect(page.locator(".look").first).to_be_visible()
 page.evaluate("document.fonts.ready")
 for im in page.locator(".look img").all():
  im.evaluate("e=>{e.loading='eager';return e.decode()}")
 # Sample the actual composed viewport, selecting only uncovered ambient pixels.
 # No CSS overrides, virtual clocks or modifications to the product.
 def capture(label):
  assert page.evaluate("document.visibilityState")== "visible",label
  mask=page.evaluate("""()=>{const pts=[];for(let y=90;y<innerHeight-80;y+=4)for(let x=4;x<innerWidth-4;x+=4){const e=document.elementFromPoint(x,y);if(e&&['BODY','MAIN','SECTION','DIV'].includes(e.tagName)&&!e.closest('.look,.card,.atelier-panel,.section-head,.look-filters,.public-header,.public-nav,footer')){const s=getComputedStyle(e);if(s.backgroundColor==='rgba(0, 0, 0, 0)'||e===document.body||e.id==='content')pts.push([x,y])}}return pts}""")
  assert mask,label+" no uncovered background sample"
  layer=page.locator(".ambient-silk")
  expect(layer).to_be_visible()
  props=layer.evaluate("e=>({opacity:Number(getComputedStyle(e).opacity),z:Number(getComputedStyle(e).zIndex),mainZ:Number(getComputedStyle(document.querySelector('main')).zIndex),state:e.dataset.motionState})")
  assert props["opacity"]>=.24 and props["z"]<props["mainZ"] and props["state"] in ("css","svg-fallback"),props
  images=[]
  for i in range(3):
   if i:page.wait_for_timeout(1900)
   images.append(Image.open(io.BytesIO(page.screenshot(path=str(OUT/(label+f"-{i}.png")),animations="allow"))).convert("RGB"))
  changed=0;tiles=0
  for a,b in itertools.combinations(images,2):
   d=ImageChops.difference(a,b)
   hits=[(x,y) for x,y in mask if max(d.getpixel((x,y)))>=7]
   if len(hits)>changed:changed=len(hits);tiles=len({(x//max(1,a.width//5),y//max(1,a.height//5)) for x,y in hits})
  assert changed>=max(80,math.ceil(len(mask)*.035)) and tiles>=3,(label,changed,len(mask),tiles,"ambient movement insufficient")
  print(json.dumps({"checkpoint":label,"elapsed_seconds":round(time.monotonic()-start,2),"ambient_sample_pixels":len(mask),"changed_pixels":changed,"engine":engine,"width":width,"theme":theme}),flush=True)
 start=time.monotonic()
 capture("baseline")
 for minute in (10,20,30):
  deadline=start+minute*60
  while time.monotonic()<deadline:
   page.wait_for_timeout(min(5000,max(1,int((deadline-time.monotonic())*1000))))
  capture(f"{minute}min")
 # Post-endurance navigation, viewer close and reload; background tab emulation is not physical device sleep.
 page.get_by_role("button",name="Explorar formas em 3D").click()
 expect(page.locator("#style-form")).to_be_visible()
 page.get_by_role("button",name="Explorar formas em 3D").click()
 expect(page.locator("#style-form")).to_have_count(0)
 page.evaluate("window.scrollTo(0,0)")
 capture("after-viewer")
 page.reload(wait_until="domcontentloaded");expect(page.locator(".look").first).to_be_visible()
 page.wait_for_timeout(1500);capture("after-reload")
 assert not errors,errors
 browser.close()
