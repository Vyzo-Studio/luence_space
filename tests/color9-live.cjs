const {chromium}=require('playwright');
const assert=require('node:assert/strict'),fs=require('node:fs');
const root='https://vyzo-studio.github.io/luence_space/';
const pause=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{
  fs.mkdirSync('qa-production',{recursive:true});
  // Pages builds asynchronously after a push. Verify the deployed markup, not the checkout.
  let ready=false;
  for(let i=0;i<24;i++){
    try{
      const [a,b]=await Promise.all(['','cores.html'].map(p=>fetch(root+p+'?qa='+Date.now(),{headers:{'Cache-Control':'no-cache'},signal:AbortSignal.timeout(12000)})));
      if(a.ok&&b.ok&&(await a.text()).includes('id="mobile-colors-tab"')&&(await b.text()).includes('color7-public.js?v=9.5')){ready=true;break;}
    }catch{}
    await pause(5000);
  }
  assert.ok(ready,'Published site did not expose the expected navigation and catalog V9.5');
  const browser=await chromium.launch({headless:true});
  try{
    for(const width of [320,390,768,1024,1440,1920]){
      const p=await browser.newPage({viewport:{width,height:900},reducedMotion:'reduce'});
      const errors=[];p.on('pageerror',e=>errors.push(String(e)));
      const response=await p.goto(root+'?qa='+Date.now(),{waitUntil:'domcontentloaded'});
      assert.equal(response.status(),200);
      const tab=p.locator(width<=900?'#mobile-colors-tab':'#nav-colors');
      await tab.waitFor({state:'visible'});
      const b=await tab.boundingBox();assert.ok(b.x>=0&&b.x+b.width<=width+1,'tab clipped '+width);
      await p.screenshot({path:'qa-production/'+width+'-home.png'});
      const rpc=p.waitForResponse(res=>res.url().includes('/rest/v1/rpc/luence_color7_public'),{timeout:25000});
      await tab.click();
      await p.waitForURL(/\/cores\.html(?:#color-gallery)?$/);
      const res=await rpc;assert.equal(res.ok(),true,'real public catalog RPC');
      const data=await res.json();assert.ok(Array.isArray(data),'catalog response not an array');
      await p.waitForFunction(()=>document.querySelector('#c7-count').textContent.includes('tonalidades'));
      assert.equal(await p.locator('#amostras-reais,.c9-swatch-card,svg image[href*="assets/color9"],img[src*="assets/color9"]').count(),0);
      const grid=p.locator('#c7-grid'); await grid.scrollIntoViewIfNeeded();
      assert.equal(await grid.locator('.c7-card').count(),Math.min(12,data.length));
      if(!data.length){assert.equal(await p.locator('#c7-empty-action').isVisible(),true);}
      for(const card of await grid.locator('.c7-card').all()){
        await card.scrollIntoViewIfNeeded();
        const imgs=card.locator('img');assert.equal(await imgs.count(),2);
        const ids=await imgs.evaluateAll(es=>es.map(e=>e.dataset.asset));assert.notEqual(ids[0],ids[1]);
        await p.waitForFunction(id=>[...document.querySelectorAll('#c7-grid img')].some(e=>e.dataset.asset===id&&e.complete&&e.naturalWidth>0),ids[0]);
        await p.waitForFunction(id=>[...document.querySelectorAll('#c7-grid img')].some(e=>e.dataset.asset===id&&e.complete&&e.naturalWidth>0),ids[1]);
      }
      assert.ok(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),'production horizontal overflow '+width);
      await p.screenshot({path:'qa-production/'+width+'-catalog-light.png'});
      await p.locator('[data-theme-switch]').click();
      assert.equal(await p.locator('html').getAttribute('data-public-theme'),'dark');
      assert.ok(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),'dark overflow '+width);
      await p.screenshot({path:'qa-production/'+width+'-catalog-dark.png'});
      assert.deepEqual(errors,[]);
      console.log('PASS live',width,'published shades',data.length);
      await p.close();
    }
  }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
