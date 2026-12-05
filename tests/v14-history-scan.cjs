'use strict';
const {execFileSync}=require('node:child_process'),fs=require('node:fs'),assert=require('node:assert/strict');
const git=(...a)=>execFileSync('git',a,{maxBuffer:64*1024*1024}).toString();
const revs=git('rev-list','--all').trim().split('\n').filter(Boolean);
const blobs=new Set();for(const line of git('rev-list','--objects','--all').split('\n')){const [id,...p]=line.split(' '),path=p.join(' ');if(/\.(html?|[cm]?js|tsx?|json|sql|md|ya?ml|txt|env|toml|ini|xml|map|css|sh)$/i.test(path)||/(^|\/)\.env(?:\.|$)/.test(path))blobs.add(id)}
let hits=0,scanned=0,skipped=0;
const rules=[new RegExp('\\bsb_'+'secret_[A-Za-z0-9_-]{12,}'),new RegExp('\\bgh[pousr]_'+'[A-Za-z0-9]{30,}'),new RegExp('\\bgithub_'+'pat_[A-Za-z0-9_]{30,}'),new RegExp('-----BEGIN (?:RSA |EC |OPENSSH |DSA )?'+'PRIVATE KEY-----'),/postgres(?:ql)?:\/\/[^:\s]+:[^@\s]+@/i];
for(const id of blobs){if(!/^[0-9a-f]{40}$/.test(id))continue;try{const size=Number(git('cat-file','-s',id));if(size>5e6){skipped++;continue}const s=git('cat-file','-p',id);scanned++;let hit=rules.some(x=>x.test(s));for(const m of s.matchAll(/\beyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+/g)){try{const p=JSON.parse(Buffer.from(m[0].split('.')[1],'base64url'));if(['service_role','supabase_admin'].includes(p.role))hit=true}catch{}}if(hit)hits++}catch{skipped++}}
console.log('V14_HISTORY_SCAN '+JSON.stringify({commits:revs.length,scannedTextBlobs:scanned,skipped,patternMatches:hits}));assert.equal(hits,0,'Possible privileged credential patterns; private review needed. No locations or values printed.');
