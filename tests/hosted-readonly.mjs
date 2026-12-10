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
