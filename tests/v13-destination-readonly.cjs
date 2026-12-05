'use strict';
const fs=require('node:fs'),assert=require('node:assert/strict');
(async()=>{
 const config=fs.readFileSync('config.js','utf8'),base=config.match(/supabaseUrl:\s*"([^"]+)"/)?.[1],key=config.match(/publishableKey:\s*"([^"]+)"/)?.[1];
 assert.equal(base,'https://ftczbzgpezammxnjtyri.supabase.co','Wrong project');
 assert.ok(key?.startsWith('sb_publishable_'),'Expected public key only');
 async function read(path){
  const res=await fetch(base+path,{method:'GET',headers:{apikey:key},redirect:'error',signal:AbortSignal.timeout(20000)});
  if(!res.ok)throw Error('Read-only endpoint '+path.split('?')[0]+' returned '+res.status);
  return res.json();
 }
 const settings=await read('/auth/v1/settings');assert.equal(settings.external?.email,true,'Email Auth disabled');
 console.log('PASS dedicated Auth public settings; email enabled; signup disabled='+String(settings.disable_signup)+'; email autoconfirm='+String(settings.mailer_autoconfirm));
 const services=await read('/rest/v1/rpc/luence_get_services');assert.ok(Array.isArray(services)&&services.length>0);
 const cms=await read('/rest/v1/rpc/luence_cms6_public');assert.ok(Array.isArray(cms.works));
 const plans=await read('/rest/v1/rpc/luence_membership_public_plans');assert.ok(plans!==null);
 const d=new Date(Date.now()+2*86400000).toISOString().slice(0,10);
 const query=new URLSearchParams({p_service_id:services[0].id,p_start:d,p_end:d});
 const availability=await read('/rest/v1/rpc/luence_schedule12_availability?'+query);
 assert.ok(Array.isArray(availability.days)&&availability.days.length===1);
 console.log('PASS dedicated Data API public services, CMS, plans and read-only availability; no private response body logged');
})().catch(e=>{console.error(e.message.replace(/sb_(?:secret|publishable)_[A-Za-z0-9_-]+/g,'[redacted]'));process.exitCode=1});
