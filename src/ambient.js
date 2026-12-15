/* Persistent Luence metallic background. No imports, storage, network or WebGL. */
(()=>{
 'use strict';
 const layer=document.querySelector('.ambient-silk');
 const fold=layer?.querySelector('.ambient-fold');
 if(!layer||!fold||layer.dataset.motionController)return;
 layer.dataset.motionController='v2';
 const preference=matchMedia('(prefers-reduced-motion: reduce)');
 let timer=0,raf=0,suspended=false,previous=null,unchanged=0,failures=0,mode='css';
 const animations=()=>typeof fold.getAnimations==='function'?fold.getAnimations():null;
 const cssAnimation=()=>animations()?.find(a=>a.animationName==='ambient-fold'||a.animationName==='ambient-fold-recovery');
 const visible=()=>!document.hidden&&!suspended&&!preference.matches;
 const signature=()=>getComputedStyle(fold).transform;
 function stopFrame(){cancelAnimationFrame(raf);raf=0}
 function clearSample(){previous=null;unchanged=0}
 function stripOverrides(){for(const prop of ['animation','animation-name','animation-duration','animation-delay','animation-iteration-count','animation-direction','animation-timing-function','animation-fill-mode','animation-play-state','transform'])fold.style.removeProperty(prop);fold.removeAttribute('transform')}
 function reduced(){stopFrame();stripOverrides();delete layer.dataset.motionCycle;delete layer.dataset.motionMode;mode='css';failures=0;clearSample();layer.dataset.motionState='reduced'}
 function svgFrame(t){
  raf=0;if(!visible()||mode!=='svg')return;
  // Same ribbon path, colors and end points as the CSS animation. SVG user coordinates.
  const u=(1-Math.cos(t*Math.PI/8000))/2;
  fold.setAttribute('transform','translate('+(-72+132*u).toFixed(2)+' '+(-27+63*u).toFixed(2)+') rotate('+(-8+15*u).toFixed(3)+' 600 450)');
  raf=requestAnimationFrame(svgFrame)
 }
 function startSVG(){
  stopFrame();stripOverrides();mode='svg';layer.dataset.motionMode='svg';
  layer.dataset.motionState='svg-fallback';clearSample();
  if(visible())raf=requestAnimationFrame(svgFrame)
 }
 function rebuildCSS(){
  stopFrame();stripOverrides();mode='css';delete layer.dataset.motionMode;
  // A different animation name forces a NEW CSS animation object, even after cancel().
  layer.dataset.motionCycle=layer.dataset.motionCycle==='b'?'a':'b';
  void getComputedStyle(fold).animationName;
  clearSample();
  const list=animations();
  if(list!==null&&!cssAnimation()){failures++;if(failures>=2)startSVG();return}
  layer.dataset.motionState='css';
 }
 function check(){
  if(preference.matches){reduced();return}
  if(!visible()){stopFrame();clearSample();return}
  if(mode==='svg'){
   if(!raf)raf=requestAnimationFrame(svgFrame);
   const current=fold.getAttribute('transform');
   if(current&&current===previous){if(++unchanged>=2){stopFrame();raf=requestAnimationFrame(svgFrame);unchanged=0}}
   else unchanged=0;
   previous=current;return
  }
  const style=getComputedStyle(fold),list=animations(),a=cssAnimation();
  if(style.animationName==='none'||style.animationPlayState==='paused'||(list!==null&&(!a||a.playState==='idle'||a.playState==='finished'||a.playState==='paused'))){
   rebuildCSS();return
  }
  const current=signature();
  if(current===previous){if(++unchanged>=2){failures++;if(failures>=2)startSVG();else rebuildCSS();return}}
  else{unchanged=0;if(previous!==null)failures=0}
  previous=current;layer.dataset.motionState='css'
 }
 function wake(){
  suspended=false;clearSample();
  if(preference.matches){reduced();return}
  if(document.hidden)return;
  if(mode==='svg'){stopFrame();raf=requestAnimationFrame(svgFrame)}
  else rebuildCSS();
  check()
 }
 function startTimer(){if(!timer)timer=setInterval(check,1800)}
 function sleep(){suspended=true;stopFrame();clearSample();clearInterval(timer);timer=0}
 document.addEventListener('visibilitychange',()=>{if(document.hidden){stopFrame();clearSample()}else wake()});
 window.addEventListener('pagehide',sleep);
 window.addEventListener('pageshow',()=>{startTimer();wake()});
 window.addEventListener('focus',wake);
 document.addEventListener('freeze',sleep);
 document.addEventListener('resume',()=>{startTimer();wake()});
 preference.addEventListener?.('change',wake);
 if(!preference.addEventListener)preference.addListener(wake);
 // Theme changes should not replace the background or require the application.
 const themeObserver=new MutationObserver(()=>{if(visible())check()});
 themeObserver.observe(document.documentElement,{attributes:true,attributeFilter:['data-theme']});
 startTimer();wake();
})();
