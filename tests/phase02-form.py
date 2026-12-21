"""Local UI contract. With --provider use real local Supabase and Mailpit only."""
import os,sys,json,threading,re,secrets
from http.server import ThreadingHTTPServer,SimpleHTTPRequestHandler
from pathlib import Path
from playwright.sync_api import sync_playwright,expect
live='--provider' in sys.argv
if live:
    ctx={}
    exec(Path('tests/phase02-provider.py').read_text().split('# Phase 02:')[0],ctx)
    ctx['sql']("with v as (insert into ls_private.account_terms_versions(terms,privacy_notice,approved_by) select 'Synthetic ordinary terms only for form regression.','Synthetic privacy notice only for form regression.',user_id from public.luence_admin_users limit 1 returning version) insert into ls_private.account_terms_current(id,version) select true, version from v on conflict(id) do update set version=excluded.version")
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
        if path=='/rest/v1/rpc/ls_account_terms':return route.fulfill(status=200,json={'configured':True,'version':'00000000-0000-4000-8000-000000000004'},headers={'access-control-allow-origin':'*'})
        if path!='/auth/v1/signup':forbidden.append(path);return route.abort()
        route.fulfill(status=429 if calls.count('/auth/v1/signup')==1 else 200,json={},headers={'access-control-allow-origin':'*'})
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
        assert calls==['/rest/v1/rpc/ls_account_terms','/auth/v1/signup']
        submit.tap()
    expect(page.get_by_role('heading',name='Confirme seu e-mail')).to_be_visible()
    assert calls.count('/auth/v1/signup')==(1 if live else 2)
    expect(page.get_by_role('button',name=re.compile('Reenviar'))).to_be_disabled()
    page.reload()
    fill('email','form@qa.invalid')
    expect(form.locator('[name=code]')).to_have_attribute('autocomplete','one-time-code')
    if live:
        fill('code',ctx['find_code']('form@qa.invalid','verificação'))
        submit.click()
        expect(page.locator('#ordinary-terms')).to_be_visible(timeout=15000)
        page.locator('#ordinary-terms [name=accepted]').check()
        page.get_by_role('button',name='Aceitar e continuar').click()
        expect(page.get_by_text('Olá, Ana Silva',exact=True)).to_be_visible(timeout=15000)
        page.reload()
        expect(page.get_by_text('Olá, Ana Silva',exact=True)).to_be_visible(timeout=15000)
        page.goto(base+'#conta/perfil')
        page.get_by_role('button',name='Sair e redefinir senha por e-mail').click()
        expect(submit).to_have_text('Solicitar código')
        fill('email','form@qa.invalid');submit.click()
        expect(page.get_by_role('heading',name='Valide o código')).to_be_visible()
        fill('code',ctx['find_code']('form@qa.invalid','Recuperação de senha'));submit.click()
        expect(submit).to_have_text('Salvar nova senha')
        assert not page.evaluate("Object.keys(localStorage).some(k=>k.startsWith('luence.session.'))")
        newpwd='Changed!2'+secrets.token_hex(10)
        fill('password',newpwd);fill('confirm',newpwd);submit.click()
        expect(submit).to_have_text('Entrar')
        fill('email','form@qa.invalid');fill('password',pwd);submit.click()
        expect(form.locator('[data-status]')).to_contain_text('inválidos')
        intent={'look':'4c75656e-6365-4000-8001-000000000002','service':'molde-f1','resume':True}
        page.evaluate("v=>sessionStorage.setItem('luence.booking.intent',JSON.stringify(v))",intent)
        page.reload()
        expect(page.get_by_text('Seu agendamento',exact=True)).to_be_visible()
        fill('email','form@qa.invalid');fill('password',newpwd);submit.click()
        expect(page.locator('#intake-form')).to_be_visible(timeout=15000)
        restored=page.evaluate("JSON.parse(sessionStorage.getItem('luence.booking.intent'))")
        assert restored['service']==intent['service'] and restored['look']==intent['look']
        print('LOCAL FORM RECOVERY AND BOOKING INTENT PASS')
    assert not forbidden
    print(name,'LOCAL PROVIDER' if live else 'SIMULATED HTTP','FORM PASS',flush=True)
    browser.close()
server.shutdown()
