// Candidate Edge Function. Deploy only after local/provider QA.
// Public GET returns only published image bytes; private reads and all writes verify JWT.
const url=Deno.env.get("SUPABASE_URL")!;
const service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const anon=Deno.env.get("SUPABASE_ANON_KEY")!;
const origins=(Deno.env.get("LUENCE_ALLOWED_ORIGINS")||"https://vyzo-studio.github.io").split(",");
const bucket="luence-private-media";
const MAX=12*1024*1024;
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
function cors(req:Request){const origin=req.headers.get("origin")||"";return origins.includes(origin)?{"Access-Control-Allow-Origin":origin,"Vary":"Origin","Access-Control-Allow-Methods":"GET,POST,OPTIONS","Access-Control-Allow-Headers":"authorization,apikey,content-type"}:{}}
function response(req:Request,data:unknown,status=200){return new Response(JSON.stringify(data),{status,headers:{"Content-Type":"application/json","Cache-Control":"no-store",...cors(req)}})}
async function serviceRpc(name:string,payload:unknown){const r=await fetch(url+"/rest/v1/rpc/"+name,{method:"POST",headers:{apikey:service,Authorization:"Bearer "+service,"Content-Type":"application/json"},body:JSON.stringify(payload)});if(!r.ok)throw new Error("Database rejected operation");return r.json()}
async function identity(req:Request){const token=req.headers.get("authorization");if(!token?.startsWith("Bearer "))return null;const r=await fetch(url+"/auth/v1/user",{headers:{apikey:anon,Authorization:token}});if(!r.ok)return null;const user=await r.json();if(!user.email_confirmed_at)return null;const check=await fetch(url+"/rest/v1/rpc/ls_admin_access",{method:"POST",headers:{apikey:anon,Authorization:token,"Content-Type":"application/json"},body:"{}"});const admin=check.ok&&(await check.json()).allowed===true;return {id:user.id as string,admin}}
function dimensions(a:Uint8Array){
 if(a.length<24)throw new Error("Invalid image");
 const v=new DataView(a.buffer,a.byteOffset,a.byteLength);
 if(a[0]===137&&a[1]===80&&a[2]===78&&a[3]===71&&a[4]===13&&a[5]===10&&a[6]===26&&a[7]===10&&String.fromCharCode(...a.slice(12,16))==="IHDR"){return {mime:"image/png",w:v.getUint32(16),h:v.getUint32(20)}}
 if(a[0]===255&&a[1]===216&&a[a.length-2]===255&&a[a.length-1]===217){let i=2;while(i+4<a.length){if(a[i++]!==255)throw new Error("Invalid JPEG");while(a[i]===255)i++;const marker=a[i++];if(marker===0xd9||marker===0xda)break;if(marker>=0xd0&&marker<=0xd7)continue;const len=v.getUint16(i);if(len<2||i+len>a.length)throw new Error("Invalid JPEG segment");if([0xc0,0xc1,0xc2,0xc3,0xc5,0xc6,0xc7,0xc9,0xca,0xcb,0xcd,0xce,0xcf].includes(marker)&&len>=8)return {mime:"image/jpeg",h:v.getUint16(i+3),w:v.getUint16(i+5)};i+=len}}
 throw new Error("Unsupported image signature");
}
async function validated(file:FormDataEntryValue|null,max:number,jpeg=false){if(!(file instanceof File)||file.size<1||file.size>max)throw new Error("Invalid file size");const bytes=new Uint8Array(await file.arrayBuffer());const info=dimensions(bytes);if(info.w<1||info.h<1||info.w>10000||info.h>10000||info.w*info.h>40_000_000||jpeg&&(info.mime!=="image/jpeg"||Math.max(info.w,info.h)>2000))throw new Error("Invalid image dimensions");return {bytes,mime:info.mime,size:bytes.length}}
async function store(path:string,bytes:Uint8Array,mime:string){const r=await fetch(url+"/storage/v1/object/"+bucket+"/"+path,{method:"POST",headers:{apikey:service,Authorization:"Bearer "+service,"Content-Type":mime,"x-upsert":"false"},body:bytes});if(!r.ok)throw new Error("Storage rejected file")}
async function remove(paths:string[]){if(paths.length)await fetch(url+"/storage/v1/object/"+bucket,{method:"DELETE",headers:{apikey:service,Authorization:"Bearer "+service,"Content-Type":"application/json"},body:JSON.stringify({prefixes:paths})})}
Deno.serve(async req=>{
 const c=cors(req);if(req.method==="OPTIONS")return new Response(null,{status:204,headers:c});
 if(!url||!service||!anon)return response(req,{error:"Environment not configured"},503);
 try{
  const u=new URL(req.url),actor=await identity(req);
  if(req.method==="GET"){
   const id=u.searchParams.get("asset")||"";if(!uuid.test(id))return response(req,{error:"Not found"},404);
   const path=await serviceRpc("ls_media_lookup",{p_id:id,p_actor:actor?.id??null,p_admin:actor?.admin??false,p_thumb:u.searchParams.get("size")==="thumb"});
   if(typeof path!=="string")return response(req,{error:"Not found"},404);
   const file=await fetch(url+"/storage/v1/object/authenticated/"+bucket+"/"+path,{headers:{apikey:service,Authorization:"Bearer "+service}});
   if(!file.ok)return response(req,{error:"Not found"},404);
   return new Response(file.body,{headers:{"Content-Type":"image/jpeg","X-Content-Type-Options":"nosniff","Cache-Control":"no-store",...c}})
  }
  if(req.method!=="POST"||!actor)return response(req,{error:"Unauthorized"},401);
  if(req.headers.get("origin")&&!Object.keys(c).length)return response(req,{error:"Origin denied"},403);
  const length=Number(req.headers.get("content-length")||0);if(length>16*1024*1024)return response(req,{error:"File too large"},413);
  const form=await req.formData();const kind=String(form.get("kind")||"");
  if(!["portfolio","inspiration","service"].includes(kind)||(kind==="portfolio"||kind==="service")&&!actor.admin)return response(req,{error:"Forbidden"},403);
  const meta=JSON.parse(String(form.get("meta")||"{}"));if(meta.consent!==true)return response(req,{error:"Consent required"},400);
  const original=await validated(form.get("original"),MAX),derivative=await validated(form.get("image"),3*1024*1024,true),thumb=await validated(form.get("thumb"),512*1024,true);
  const id=crypto.randomUUID(),paths=[id+"/original."+(original.mime==="image/png"?"png":"jpg"),id+"/image.jpg",id+"/thumb.jpg"],written:string[]=[];
  try{
   for(const [i,item] of [original,derivative,thumb].entries()){await store(paths[i],item.bytes,item.mime);written.push(paths[i])}
   const payload={p_actor:actor.id,p_id:id,p_original_mime:original.mime,p_original_size:original.size,p_meta:meta,p_public_url:(Deno.env.get("LUENCE_PUBLIC_API_URL")||url)+"/functions/v1/luence-media?asset="+id};
   const result=kind==="service"?await serviceRpc("ls_service_media_register",payload):await serviceRpc("ls_media_register",{...payload,p_kind:kind});
   return response(req,result);
  }catch{await remove(written);return response(req,{error:"Upload not committed"},400)}
 }catch{return response(req,{error:"Invalid request"},400)}
});
