// A disabled feature is not delivered. Positive gate remains red until real hosted proof.
import {config} from '../src/config.mjs';
import {readFileSync} from 'node:fs';
const manifest=JSON.parse(readFileSync('assets/current-lookbook.json','utf8'));
const headers={apikey:config.publishableKey,'Content-Type':'application/json'};
async function rpc(name){const r=await fetch(config.url+'/rest/v1/rpc/'+name,{method:'POST',headers,body:'{}'});if(!r.ok)throw Error(name+' HTTP '+r.status);return r.json()}
const status=await rpc('ls_operational_status'),content=await rpc('ls_content'),fail=[];
for(const k of ['account_ready','admin_ready','booking_ready','media_ready'])if(!status[k])fail.push(k);
for(const k of ['signupEnabled','recoveryEnabled'])if(!config[k])fail.push(k);
const ids=new Set(content.portfolio.map(p=>p.id));for(const p of manifest)if(!ids.has(p.id))fail.push('missing look '+p.id);
fail.push('Hosted authenticated admin/customer journeys and delivered numeric OTP not yet evidenced');
console.error('COMPLETE PRODUCT FAIL\n'+fail.join('\n'));process.exitCode=1;
