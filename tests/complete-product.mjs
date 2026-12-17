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
// Missing or unverified human-reviewed evidence is a failure, not a permanent
// unconditional failure. Keep evidence redacted; isolated tests cannot close it.
const evidence=JSON.parse(readFileSync('docs/PHASE02_2_RELEASE_EVIDENCE.json','utf8'));
for(const k of ['external_numeric_confirmation_delivery','hosted_identity_verification_and_session','hosted_numeric_recovery_and_password_replacement','account_terms_privacy_and_recording','hosted_admin_mfa_and_protected_operations','hosted_calendar_booking_and_cleanup','hosted_customer_isolation_and_session_lifecycle','full_public_journey_and_regressions']){
 const e=evidence.checks?.[k];if(e?.status!=='VERIFIED'||typeof e.evidence!=='string'||!e.evidence.trim())fail.push('Missing verified hosted acceptance: '+k);
}
if(fail.length){console.error('COMPLETE PRODUCT FAIL\n'+fail.join('\n'));process.exitCode=1}else console.log('COMPLETE PRODUCT: operational gates and recorded reviewed evidence pass');
