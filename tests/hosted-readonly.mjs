// Production read-only smoke: no login/signup, customer data, writes or attack tests.
import {config} from '../src/config.mjs';
import assert from 'node:assert/strict';
import {publicCatalog} from '../src/public-catalog.mjs';
assert.equal(config.url,'https://ftczbzgpezammxnjtyri.supabase.co');
assert.match(config.publishableKey,/^sb_publishable_/);
const headers={apikey:config.publishableKey};
const auth=await fetch(config.url+'/auth/v1/settings',{headers});
assert.equal(auth.status,200,'Hosted auth settings unavailable');
console.log('HOSTED AUTH ENDPOINT READ PASS');
const result=await fetch(config.url+'/rest/v1/luence_services?select=id,name,price_cents&active=eq.true',{headers});
assert.equal(result.status,200,'Legacy public catalog read unavailable');
const legacy=await result.json();
const canonical=rows=>rows.map(r=>[r.id,r.name,r.price_cents]).sort((a,b)=>a[0].localeCompare(b[0]));
console.log('HOSTED LEGACY CATALOG READ PASS; active count='+legacy.length);
console.log('HOSTED CATALOG MATCHES APPROVED='+String(JSON.stringify(canonical(legacy))===JSON.stringify(canonical(publicCatalog))));
if(config.publicApiReady){
 const res=await fetch(config.url+'/rest/v1/rpc/ls_catalog',{method:'POST',headers:{...headers,'Content-Type':'application/json'},body:'{}'});
 assert.equal(res.status,200);
 assert.deepEqual(canonical(await res.json()),canonical(publicCatalog));
}else console.log('HOSTED NEW RPC RELEASE GATE CLOSED');
