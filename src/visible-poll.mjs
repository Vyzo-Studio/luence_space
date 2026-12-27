// One in-flight request per view. Stop when the owner is detached or stale.
// No subscription broadcasts customer data; reads retain existing RPC authorization.
export function visiblePoll({active,poll,interval=30000,onError=()=>{}}){
 let timer,stopped=false,pending=false;
 const stop=()=>{stopped=true;clearTimeout(timer);document.removeEventListener('visibilitychange',wake)};
 const schedule=()=>{if(stopped)return;clearTimeout(timer);timer=setTimeout(tick,interval)};
 async function tick(){
  if(stopped||!active()){stop();return}
  if(document.hidden||pending){schedule();return}
  pending=true;
  try{await poll()}catch(e){if(!stopped&&active())onError(e)}finally{pending=false;if(!active())stop();else schedule()}
 }
 function wake(){if(!document.hidden&&!pending){clearTimeout(timer);tick()}}
 document.addEventListener('visibilitychange',wake);schedule();
 return stop
}
