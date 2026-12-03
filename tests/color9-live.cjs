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
      if(a.ok&&b.ok&&(await a.text()).includes('id="mobile-colors-tab"')&&(await b.text()).includes('id="vitrine-cores"')){ready=true;break;}
    }catch{}
    await pause(5000);
  }
  assert.ok(ready,'Published site did not expose the expected navigation and reference gallery');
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
      await p.waitForURL('**/cores.html#vitrine-cores');
      const res=await rpc;assert.equal(res.ok(),true,'real public catalog RPC');
      const data=await res.json();assert.ok(Array.isArray(data),'catalog response not an array');
      const gallery=p.locator('#amostras-reais');await gallery.scrollIntoViewIfNeeded();
      for(const img of await gallery.locator('img').all()){
        await img.scrollIntoViewIfNeeded();
        await img.evaluate(async e=>{await e.decode();if(!e.naturalWidth)throw Error('Image did not load')});
      }
      assert.equal(await gallery.locator('img').count(),3);assert.equal(await p.locator('.c9-swatch-card').count(),32);assert.equal(await p.locator('.c9-swatch-card svg clipPath rect').count(),32);await p.evaluate(async()=>{for(const source of ['assets/color9/cartela-dz-atracao.jpg','assets/color9/mostruario-geral.jpg']){const image=new Image();image.src=source;await image.decode();if(!image.naturalWidth)throw Error('Missing photographic source '+source')}});assert.equal(await p.locator('.c9-swatch-card[data-collection=dz]').count(),12);await p.locator('#c9-swatch-search').fill('004');assert.equal(await p.locator('.c9-swatch-card:visible').count(),1);await p.locator('#c9-swatch-reset').click();await p.locator('#vitrine-cores').scrollIntoViewIfNeeded();await p.screenshot({path:'qa-production/'+width+'-individual-shades.png'});
      assert.ok(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),'production horizontal overflow '+width);
      await gallery.scrollIntoViewIfNeeded();
      await p.screenshot({path:'qa-production/'+width+'-references.png'});
      assert.deepEqual(errors,[]);
      console.log('PASS live',width,'published shades',data.length);
      await p.close();
    }
  }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
