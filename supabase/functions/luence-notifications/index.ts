// Candidate adapter: explicitly disabled unless the owner approves provider, sender,
// terms and recipient policy. Invocation uses an independent scheduler secret.
const url=Deno.env.get("SUPABASE_URL")||"";
const service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")||"";
const workerSecret=Deno.env.get("LUENCE_NOTIFICATION_WORKER_SECRET")||"";
const enabled=Deno.env.get("LUENCE_NOTIFICATION_ENABLED")==="true";
const mode=Deno.env.get("LUENCE_NOTIFICATION_MODE")||"disabled";
const sender=Deno.env.get("LUENCE_NOTIFICATION_SENDER")||"";
const apiKey=Deno.env.get("LUENCE_RESEND_API_KEY")||"";
const allowlist=new Set((Deno.env.get("LUENCE_NOTIFICATION_TEST_RECIPIENTS")||"").split(",").map(x=>x.trim().toLowerCase()).filter(Boolean));
type Outcome={outcome:"sent"|"retry"|"failed";error:string|null};
async function rpc(name:string,body:unknown){
 const r=await fetch(url+"/rest/v1/rpc/"+name,{method:"POST",headers:{apikey:service,Authorization:"Bearer "+service,"Content-Type":"application/json"},body:JSON.stringify(body),signal:AbortSignal.timeout(10000)});
 if(!r.ok)throw new Error("Queue RPC failed");
 return r.json();
}
function equal(a:string,b:string){const x=new TextEncoder().encode(a),y=new TextEncoder().encode(b);let diff=x.length^y.length;for(let i=0;i<Math.max(x.length,y.length);i++)diff|=(x[i]||0)^(y[i]||0);return diff===0}
async function deliver(p:{recipient:string;subject:string;body:string;event_id:string}):Promise<Outcome>{
 if(mode==="test"&&!allowlist.has(p.recipient.toLowerCase()))return {outcome:"failed",error:"invalid_destination"};
 try{
 const r=await fetch("https://api.resend.com/emails",{method:"POST",headers:{Authorization:"Bearer "+apiKey,"Content-Type":"application/json","Idempotency-Key":"luence-booking/"+p.event_id},body:JSON.stringify({from:sender,to:[p.recipient],subject:p.subject,text:p.body}),signal:AbortSignal.timeout(12000)});
 if(r.ok){const result=await r.json();return result.id?{outcome:"sent",error:null}:{outcome:"retry",error:"provider_unavailable"}}
 if(r.status===429)return {outcome:"retry",error:"rate_limit"};
 if(r.status>=500)return {outcome:"retry",error:"provider_unavailable"};
 return {outcome:"failed",error:"provider_rejected"};
 }catch{return {outcome:"retry",error:"timeout"}}
}
Deno.serve(async req=>{
 if(req.method!=="POST"||workerSecret.length<32||!equal(req.headers.get("x-worker-secret")||"",workerSecret))return new Response(null,{status:403});
 if(!enabled||!["test","production"].includes(mode)||!service||!url||!sender||!apiKey||(mode==="test"&&!allowlist.size))return Response.json({enabled:false},{status:503});
 // Small sequential batch keeps each network call within the 2-minute lease.
 try{
 const events=await rpc("ls_notification_claim",{p_limit:3});
 let accepted=0,failed=0,retry=0,obsolete=0;
 for(const e of events){
  const p=await rpc("ls_notification_context",{p_id:e.id,p_lease:e.lease_token});
  if(p.obsolete){obsolete++;continue}
  const result:Outcome=p.eligible?await deliver(p):{outcome:"failed",error:"invalid_destination"};
  await rpc("ls_notification_settle",{p_id:e.id,p_lease:e.lease_token,p_outcome:result.outcome,p_error:result.error});
  if(result.outcome==="sent")accepted++;else if(result.outcome==="failed")failed++;else retry++;
 }
 // Provider accepted, not proof of inbox delivery. No recipient addresses in logs/results.
 return Response.json({accepted,failed,retry,obsolete});
 }catch{return Response.json({error:"Queue processing incomplete; retry after lease"},{status:503})}
});
