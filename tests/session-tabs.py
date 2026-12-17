"""Synthetic isolated HTTP fixture; tests browser session coordination, never real customer data."""
import re,time,os
from playwright.sync_api import sync_playwright
URL=os.getenv("LUENCE_TEST_URL","http://127.0.0.1:8000/luence_space/")
with sync_playwright() as p:
 for name,engine in [("chromium",p.chromium),("webkit",p.webkit)]:
  browser=engine.launch(executable_path=os.getenv("CHROMIUM_PATH") if name=="chromium" else None)
  ctx=browser.new_context()
  calls=[]
  ctx.route(re.compile(r"/src/config\.mjs(?:\?.*)?$"),lambda r:r.fulfill(content_type="text/javascript",body='export const config={url:"https://qa.supabase.co",publishableKey:"sb_publishable_SYNTHETIC_QA_ONLY",writesEnabled:true}'))
  def serve(route):
   if "grant_type=refresh_token" in route.request.url:
    calls.append(route.request.post_data_json["refresh_token"])
    route.fulfill(json={"access_token":"new-access","refresh_token":"new-refresh","expires_at":int(time.time())+3600,"user":{"id":"qa"}})
   else:route.fulfill(json={"id":"qa"})
  ctx.route("https://qa.supabase.co/**",serve)
  # Load only a neutral local document: no application boot or actual backend requests.
  a,b=ctx.new_page(),ctx.new_page()
  for page in (a,b):
   page.goto(URL+"assets/brand-text-v1.svg")
  a.evaluate("""()=>localStorage.setItem('luence.session.v1.https://qa.supabase.co',JSON.stringify({access_token:'old-access',refresh_token:'old-refresh',expires_at:1}))""")
  for page in (a,b):
   page.evaluate("""async()=>{window.qaApi=await import('../src/api.mjs?v=phase01-closeout-20261214')}""")
  assert a.evaluate("!!navigator.locks"),name+" no Web Locks support"
  for page in (a,b):page.evaluate("()=>{window.qaResult=window.qaApi.user()}")
  for page in (a,b):assert page.evaluate("()=>window.qaResult")=={"id":"qa"}
  assert calls==["old-refresh"],(name,calls)
  print("CROSS_TAB_REFRESH_PASS",name,flush=True)
  a.evaluate("()=>window.qaApi.logout()")
  assert b.evaluate("()=>window.qaApi.user()") is None
  print("CROSS_TAB_LOGOUT_PASS",name,flush=True)
  a.evaluate("""()=>localStorage.setItem('luence.session.v1.https://qa.supabase.co',JSON.stringify({access_token:'expired',refresh_token:'offline',expires_at:1}))""")
  a.route('https://qa.supabase.co/**',lambda route:route.abort())
  assert a.evaluate('()=>window.qaApi.logout().then(()=>false,()=>true)')
  assert b.evaluate('()=>window.qaApi.user()') is None
  print("OFFLINE_LOCAL_LOGOUT_PASS",name,flush=True)
  browser.close()
