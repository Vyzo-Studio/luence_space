// Production read-only probe. No credentials beyond publishable key, no writes or customer reads.
import {config} from '../src/config.mjs';
import assert from 'node:assert/strict';
import {publicCatalog} from '../src/public-catalog.mjs';
assert.equal(config.url,'https://ftczbzgpezammxnjtyri.supabase.co');
assert.match(config.publishableKey,/^sb_publishable_/);
const headers={apikey:config.publishableKey};
const auth=await fetch(config.url+'/auth/v1/settings',{headers});
assert.equal(auth.status,200,'Hosted auth settings unavailable');
console.log('HOSTED AUTH ENDPOINT READ PASS');
const legacy=await fetch(config.url+'/rest/v1/luence_services?select=id,name,price_cents&active=eq.true',{headers});
console.log('HOSTED LEGACY CATALOG HTTP '+legacy.status+'; never use legacy as current public catalog');
const current=await fetch(config.url+'/rest/v1/rpc/ls_catalog',{method:'POST',headers:{...headers,'Content-Type':'application/json'},body:'{}'});
console.log('HOSTED AUTHORITATIVE CATALOG HTTP '+current.status);
assert.equal(current.status,200,'Authoritative hosted catalog not accessible; release gate remains blocked');
const canonical=rows=>rows.map(r=>[r.id,r.name,r.price_cents]).sort((a,b)=>a[0].localeCompare(b[0]));
assert.deepEqual(canonical(await current.json()),canonical(publicCatalog));
assert.equal(config.publicApiReady,true,'Hosted catalog is available but frontend data release has not been activated');
console.log('HOSTED AUTHORITATIVE CATALOG PASS');

const settings=await auth.json();console.log('HOSTED SAFE AUTH SETTINGS '+JSON.stringify({email:settings.external?.email,disable_signup:settings.disable_signup,mailer_autoconfirm:settings.mailer_autoconfirm,totp:settings.mfa?.totp}));
const content=await fetch(config.url+'/rest/v1/rpc/ls_content',{method:'POST',headers:{...headers,'Content-Type':'application/json'},body:'{}'});
assert.equal(content.status,200,'Hosted lookbook unavailable');
const published=(await content.json()).portfolio;assert.ok(published.length>0);
assert.equal(new Set(published.map(x=>x.id)).size,published.length);
for(const p of published){const image=await fetch(p.image_url);assert.equal(image.status,200,'Published asset unavailable: '+p.id);assert.ok((image.headers.get('content-type')||'').startsWith('image/'))}
console.log('HOSTED LOOKBOOK READ PASS '+published.length);
const missing=await fetch(config.url+'/functions/v1/luence-media?asset=00000000-0000-4000-8000-000000000000',{headers});
assert.equal(missing.status,404,'Media endpoint not correctly rejecting an unknown asset');
console.log('HOSTED MEDIA ENDPOINT PASS');
