"""Actual elapsed 30-minute browser evidence; no fake/accelerated clock."""
import os, time, pathlib, io, json
from PIL import Image, ImageChops
from playwright.sync_api import sync_playwright, expect
OUT=pathlib.Path("test-results/endurance");OUT.mkdir(parents=True,exist_ok=True)
URL="http://127.0.0.1:8000/luence_space/"
engine=os.environ["QA_ENGINE"]
width=int(os.environ["QA_WIDTH"])
theme=os.environ["QA_THEME"]
with sync_playwright() as p:
 browser=getattr(p,engine).launch()
 page=browser.new_page(viewport={"width":width,"height":844 if width<768 else 1000},reduced_motion="no-preference")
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
  first=page.screenshot(path=str(OUT/(label+"-a.png")),animations="allow")
  page.wait_for_timeout(1100)
  second=page.screenshot(path=str(OUT/(label+"-b.png")),animations="allow")
  im1=Image.open(io.BytesIO(first)).convert("RGB");im2=Image.open(io.BytesIO(second)).convert("RGB")
  d=ImageChops.difference(im1,im2)
  changed=sum(1 for x,y in mask if max(d.getpixel((x,y)))>=5)
  assert changed>=8,(label,changed,len(mask),"ambient pixels did not move")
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
