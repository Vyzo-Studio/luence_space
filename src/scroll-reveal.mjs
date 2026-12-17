/* Editorial entrance only. Content is visible by default, even without JS.
   No transforms on sections, cards containing controls, ambient SVG or WebGL. */
const SELECTORS=[
 '.hero-copy h1','.hero-copy > p','.hero-photos .hero-main','.hero-photos .hero-detail',
 '.section-head h2','.section > h2',
 '.service-card .promo-label','.service-card h3','.service-card .price','.service-card .included','.service-card .service-detail','.service-card > p.muted',
 '.comparison > h3','.comparison > div > strong','.comparison > div > p',
 '.look .photo-button img','.look-caption .look-category','.look-caption h3',
 '.atelier-panel > div:first-child > h2','.atelier-panel > div:first-child > p',
 '.professional-gallery img','.professional-copy > h2','.professional-role','.professional-bio','.professional-details li','.professional-studio-note',
 '.process li > strong','.process li > p','.booking-banner h2','.booking-banner p',
 '.faq details > p','.faq .payment-methods span',
 ':scope > h1',':scope > p.muted','.section > p'
].join(',');
const GROUP='.service-card,.look,.professional-gallery,.professional-copy,.hero-copy,.hero-photos,.comparison,.atelier-panel,.process li,.booking-banner,.faq details,.section-head,.section';
const BLOCK='form,dialog,[role="dialog"],#atelier-controls,[hidden],nav,canvas,svg,.ambient-silk,.sculpture-layer';
const CONTROL='a,button,input,textarea,select,summary,[contenteditable],[role="button"]';
const DURATION=840,STAGGER=90,MAX_DELAY=270;
export function createScrollReveal(root){
 const noop={scan(){},begin(){}};
 if(!root||typeof IntersectionObserver!=='function'||typeof Element.prototype.animate!=='function'||typeof MutationObserver!=='function')return noop;
 const preference=matchMedia('(prefers-reduced-motion: reduce)');
 const narrow=matchMedia('(max-width:760px)');
 const translated=typeof CSS!=='undefined'&&CSS.supports('translate','0px 18px');
 const pending=new Map(),active=new Map(),seen=new Set();
 let routeKey=null,scheduled=false,sequence=0;
 const eligible=el=>!el.closest(BLOCK)&&(!el.closest(CONTROL)||el.matches('.photo-button img'))&&el.getClientRects().length>0;
 const groups=el=>el.closest(GROUP)||root;
 function keyFor(el,group){
  const service=group.querySelector?.('[data-service]')?.dataset.service;
  const look=group.querySelector?.('[data-lightbox]')?.dataset.lightbox;
  const groupKey=service||look||group.className||group.tagName;
  const value=el.tagName==='IMG'?(el.getAttribute('src')||'')+'|'+(el.alt||''):(el.textContent||'').trim().replace(/\s+/g,' ');
  return groupKey+'|'+el.tagName+'|'+el.className+'|'+value;
 }
 function finish(el){
  const job=active.get(el);if(!job)return;
  active.delete(el);clearTimeout(job.timer);
  job.animation.onfinish=null;job.animation.oncancel=null;
  try{job.animation.cancel()}catch{}
  el.dataset.revealState='done';
 }
 function finishAll(){for(const el of [...active.keys()])finish(el)}
 function done(el,info){seen.add(info.key);el.dataset.revealState='done'}
 function stopPending(){observer.disconnect();pending.clear()}
 function start(el,info,delay){
  if(seen.has(info.key)||preference.matches||document.hidden||!eligible(el)){done(el,info);return}
  const rect=el.getBoundingClientRect();
  if(rect.bottom<=0||rect.top>innerHeight+100){done(el,info);return}
  // Rapid scroll bursts must never queue invisible content. Cap concurrent
  // blur surfaces and drop excess effects rather than delaying readability.
  const maxActive=narrow.matches?12:18,maxBlur=narrow.matches?4:7;
  if(active.size>=maxActive){done(el,info);return}
  const style=getComputedStyle(el);
  const originalOpacity=Number(style.opacity);
  if(!Number.isFinite(originalOpacity)||originalOpacity<=0){done(el,info);return}
  const originalFilter=style.filter==='none'?'none':style.filter;
  const blur=[...active.values()].filter(j=>j.blur).length<maxBlur&&originalFilter==='none';
  const frames=[{opacity:Math.min(.12,originalOpacity),filter:blur?'blur(7px)':originalFilter},{opacity:originalOpacity,filter:originalFilter}];
  // Individual translate composes with existing hover transforms and photo geometry.
  if(translated&&style.translate==='none'){frames[0].translate='0px 20px';frames[1].translate='0px 0px'}
  done(el,info);
  try{
   const animation=el.animate(frames,{duration:DURATION,delay,easing:'cubic-bezier(0.22, 1, 0.36, 1)',fill:'backwards'});
   const job={animation,blur,timer:0};active.set(el,job);
   el.dataset.revealState='active';el.dataset.revealDelay=String(delay);
   animation.onfinish=()=>finish(el);animation.oncancel=()=>finish(el);
   // Commit the initial pose before progressing the animation clock. WebKit
   // can skip the entire short effect when desktop layout/compositing work
   // delays its first paint. Two native frames preserve the original pose,
   // easing, duration and stagger without changing the ambient animation.
   animation.pause();animation.currentTime=0;
   // Absolute fail-open watchdog: if painting or playback is unavailable,
   // never leave content blurred or translucent indefinitely.
   job.timer=setTimeout(()=>finish(el),DURATION+delay+2000);
   requestAnimationFrame(()=>requestAnimationFrame(()=>{
    if(active.get(el)!==job)return;
    try{
     animation.play();clearTimeout(job.timer);
     job.timer=setTimeout(()=>finish(el),DURATION+delay+160);
    }catch{finish(el)}
   }));
  }catch{el.dataset.revealState='done'}
 }
 const observer=new IntersectionObserver(entries=>{
  const counts=new Map();
  // Allocate scarce blur surfaces to headings, then photographs, before
  // secondary copy. Preserve group staggering even during a large scroll jump.
  const priority=entry=>entry.target.matches('h1,h2,h3')?0:entry.target.matches('img')?1:entry.target.matches('.price,.included')?2:3;
  const ordered=entries.filter(entry=>entry.isIntersecting&&pending.has(entry.target)).sort((a,b)=>priority(a)-priority(b)||Math.abs(a.boundingClientRect.top-innerHeight*.45)-Math.abs(b.boundingClientRect.top-innerHeight*.45));
  for(const entry of ordered){
   const el=entry.target,info=pending.get(el);
   if(!info||!entry.isIntersecting)continue;
   pending.delete(el);observer.unobserve(el);
   if(!el.isConnected||!root.contains(el))continue;
   const n=counts.get(info.group)||0;counts.set(info.group,n+1);
   start(el,info,Math.min(MAX_DELAY,(n+info.offset)*STAGGER));
  }
 },{rootMargin:'0px 0px 72px 0px',threshold:.01});
 function scan(){
  for(const [el] of pending)if(!root.contains(el)||!eligible(el)){observer.unobserve(el);pending.delete(el)}
  for(const el of [...active.keys()])if(!root.contains(el)||!eligible(el))finish(el);
  if(preference.matches||document.hidden)return;
  const groupOffsets=new Map();
  for(const el of root.querySelectorAll(SELECTORS)){
   if(!eligible(el)||el.dataset.revealState||pending.has(el))continue;
   const group=groups(el),key=keyFor(el,group);
   if(seen.has(key)){el.dataset.revealState='done';continue}
   const parent=group.parentElement;
   let offset=0;
   if(group.matches('.service-card,.look,.process li')){
    if(!groupOffsets.has(parent))groupOffsets.set(parent,new Map());
    const map=groupOffsets.get(parent);
    if(!map.has(group))map.set(group,map.size);
    offset=map.get(group)%3;
   }
   pending.set(el,{key,group,offset});observer.observe(el);
  }
 }
 function queueScan(){
  if(scheduled)return;scheduled=true;
  const version=sequence;
  queueMicrotask(()=>{scheduled=false;if(version===sequence)scan();else queueScan()});
 }
 const mutations=new MutationObserver(queueScan);
 mutations.observe(root,{childList:true,subtree:true,attributes:true,attributeFilter:['hidden','open']});
 function begin(route){
  if(route===routeKey)return;
  routeKey=route;sequence++;finishAll();stopPending();seen.clear();
 }
 function resume(){if(!document.hidden&&!preference.matches){stopPending();scan()}}
 function changePreference(){finishAll();stopPending();if(!preference.matches)scan()}
 if(preference.addEventListener)preference.addEventListener('change',changePreference);
 else preference.addListener(changePreference);
 document.addEventListener('visibilitychange',()=>{if(document.hidden)finishAll();else resume()});
 window.addEventListener('pagehide',()=>{finishAll();stopPending()});
 window.addEventListener('pageshow',resume);
 // Never conceal focused controls or their photographic labels.
 root.addEventListener('focusin',event=>{
  for(const el of [...active.keys()])if(el.contains(event.target)||event.target.contains(el))finish(el);
 });
 return {scan,begin};
}
