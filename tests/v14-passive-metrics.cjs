'use strict';
const {chromium}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs');
const local='http://127.0.0.1:8080/',published='https://vyzo-studio.github.io/luence_space/';
const paths=['index.html','membership.html','admin3.html','admin.html','membership-admin.html','privacidade.html','cores.html'];
(async()=>{const b=await chromium.launch();try{for(const [env,base] of [['candidate',local],['published',published]])for(const width of [390,1440])for(const page of paths){
 const p=await b.newPage({viewport:{width,height:900},reducedMotion:'no-preference'});const errors=[],failed=[],responses=[],external=new Set();let blocked=0;
 // Public-only navigation. Do not execute any hosted RPC, Auth or write request.
 await p.route('**/*',r=>{const q=r.request(),u=new URL(q.url());if(q.method()!=='GET'||u.hostname.endsWith('.supabase.co')||u.hostname==='wa.me'){blocked++;return r.abort()}if(u.protocol==='https:'&&u.hostname!=='vyzo-studio.github.io'){external.add(u.hostname);if(!['fonts.googleapis.com','fonts.gstatic.com','cdn.jsdelivr.net'].includes(u.hostname))return r.abort()}return r.continue()});
 await p.addInitScript(()=>{window.__v14perf={lcp:null,cls:0};try{new PerformanceObserver(l=>{for(const e of l.getEntries())window.__v14perf.lcp=e.startTime}).observe({type:'largest-contentful-paint',buffered:true});new PerformanceObserver(l=>{for(const e of l.getEntries())if(!e.hadRecentInput)window.__v14perf.cls+=e.value}).observe({type:'layout-shift',buffered:true})}catch{}});
 p.on('pageerror',()=>errors.push('pageerror'));p.on('requestfailed',r=>{const u=new URL(r.url());if(!u.hostname.endsWith('.supabase.co')&&r.method()==='GET')failed.push(u.hostname)});p.on('response',r=>responses.push(r.status()));
 const res=await p.goto(base+page,{waitUntil:'load',timeout:25000});await p.waitForTimeout(750);
 const info=await p.evaluate(()=>{const n=performance.getEntriesByType('navigation')[0],r=performance.getEntriesByType('resource');return {load_ms:Math.round(n.loadEventEnd),lcp_ms:window.__v14perf.lcp===null?null:Math.round(window.__v14perf.lcp),cls:Number(window.__v14perf.cls.toFixed(3)),resources:r.length,transfer_bytes:r.reduce((n,x)=>n+x.transferSize,0),overflow:Math.max(0,document.documentElement.scrollWidth-innerWidth),forms:document.forms.length,buttons:document.querySelectorAll('button').length,catalogLinks:document.querySelectorAll('a[href*="cores.html"]').length,retired:document.body.innerText.includes('descontinuada'),motion:!!document.querySelector('link[href*="ambient-hotfix"]')}});
 console.log('V14_METRIC '+JSON.stringify({env,page,width,http:res?.status(),...info,blockedApi:blocked,errors:errors.length,failedGet:failed.length,httpErrors:responses.filter(x=>x>=400).length,external:[...external].sort()}));
 await p.close();
 }}finally{await b.close()}})().catch(e=>{console.error('V14 passive measurement failed: '+e.name);process.exitCode=1});
