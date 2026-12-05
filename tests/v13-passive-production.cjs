'use strict';
const assert=require('node:assert/strict');
(async()=>{
 const base='https://vyzo-studio.github.io/luence_space/';
 const paths=['','membership.html','admin3.html'];
 let count=0;
 for(const path of paths){
  const response=await fetch(base+path,{method:'GET',redirect:'error',signal:AbortSignal.timeout(20000)});
  assert.equal(response.ok,true,'Public page returned non-success');
  assert.match(response.headers.get('content-type')||'',/text\/html/i);
  const html=await response.text();
  assert.match(html,/<html\b/i);
  const headers=['content-security-policy','strict-transport-security','x-content-type-options','referrer-policy','permissions-policy'];
  console.log('PASS passive HTTPS HTML page '+(++count)+'; selected security headers present '+headers.filter(h=>response.headers.has(h)).length+'/'+headers.length);
 }
})().catch(()=>{console.error('Passive production reachability check failed; investigate privately.');process.exitCode=1;});
