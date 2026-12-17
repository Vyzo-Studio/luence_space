"""Local UI contract. With --provider use real local Supabase and Mailpit only."""
import os,sys,json,threading,re,secrets
from http.server import ThreadingHTTPServer,SimpleHTTPRequestHandler
from pathlib import Path
from playwright.sync_api import sync_playwright,expect
live='--provider' in sys.argv
if live:
    ctx={}
    exec(Path('tests/phase02-provider.py').read_text().split('# Phase 02:')[0],ctx)
class Quiet(SimpleHTTPRequestHandler):
    def log_message(self,*args):pass
server=ThreadingHTTPServer(('127.0.0.1',0),Quiet)
threading.Thread(target=server.serve_forever,daemon=True).start()
base='http://127.0.0.1:'+str(server.server_port)+'/'
origin='https://isolated.supabase.co'
config='export const config='+json.dumps(dict(url=origin,publishableKey='sb_publishable_local_only',accountEnabled=True,signupEnabled=True,recoveryEnabled=True,writesEnabled=True,adminEnabled=False,publicApiReady=True))
forbidden=[]
with sync_playwright() as pw:
 for name in (['chromium'] if live else ['chromium','webkit','firefox']):
    browser=getattr(pw,name).launch(executable_path=os.getenv('CHROMIUM_PATH') if name=='chromium' else None)
    page=browser.new_page(viewport={'width':360,'height':800},has_touch=True)
    calls=[]
    def intercept(route):
        r=route.request
        if r.url.startswith(base+'src/config.mjs'):return route.fulfill(content_type='application/javascript',body=config)
        if r.url.startswith(base):return route.continue_()
        if not r.url.startswith(origin+'/'):return route.abort()
        path=r.url[len(origin):]
        calls.append(path)
        if path=='/auth/v1/signup':
            data=r.post_data_json
            assert data['data']['phone']=='+5561999998888' and data['email']=='form@qa.invalid'
        if live:
            headers={'apikey':ctx['KEY'],'content-type':'application/json'}
            if 'authorization' in r.headers:headers['authorization']=r.headers['authorization']
            response=page.request.fetch(ctx['URL']+path,method=r.method,data=r.post_data,headers=headers,max_redirects=0)
            return route.fulfill(response=response,headers={'access-control-allow-origin':'*','content-type':'application/json'})
        if path!='/auth/v1/signup':forbidden.append(path);return route.abort()
        route.fulfill(status=429 if len(calls)==1 else 200,json={},headers={'access-control-allow-origin':'*'})
    page.route('**/*',intercept)
    page.goto(base+'#conta/cadastro')
    form=page.locator('#auth')
    submit=form.locator('[type=submit]')
    submit.tap()
    assert form.locator('[aria-invalid=true]').count()==7 and not calls
    pwd='Strong!1'+secrets.token_hex(10)
    def fill(k,v):form.locator('[name='+k+']').fill(v)
    fill('first_name','123');expect(form.locator('#hint-first_name')).to_be_visible()
    fill('first_name','Ana');fill('last_name','Silva')
    phone=form.locator('[name=phone]')
    phone.press_sequentially('+5561999998888')
    expect(phone).to_have_value('(61) 99999-8888')
    phone.press('End');phone.press('Backspace');phone.press('8')
    expect(phone).to_have_value('(61) 99999-8888')
    fill('email','Form@QA.invalid');fill('password',pwd);fill('confirm','wrong')
    expect(form.locator('#hint-confirm')).to_be_visible()
    fill('confirm',pwd);form.locator('[name=account_ack]').check()
    expect(submit).to_be_enabled()
    form.evaluate('f=>{f.requestSubmit();f.requestSubmit()}')
    if not live:
        expect(submit).to_have_text('Tentar novamente')
        assert calls==['/auth/v1/signup']
        submit.tap()
    expect(page.get_by_role('heading',name='Confirme seu e-mail')).to_be_visible()
    assert calls.count('/auth/v1/signup')==(1 if live else 2)
    expect(page.get_by_role('button',name=re.compile('Reenviar'))).to_be_disabled()
    page.reload()
    fill('email','form@qa.invalid')
    expect(form.locator('[name=code]')).to_have_attribute('autocomplete','one-time-code')
    if live:
        fill('code',ctx['find_code']('form@qa.invalid','Confirmação'))
        submit.click()
        expect(page.get_by_text('Olá, Ana Silva',exact=True)).to_be_visible(timeout=15000)
        page.reload()
        expect(page.get_by_text('Olá, Ana Silva',exact=True)).to_be_visible(timeout=15000)
    assert not forbidden
    print(name,'LOCAL PROVIDER' if live else 'SIMULATED HTTP','FORM PASS',flush=True)
    browser.close()
server.shutdown()
