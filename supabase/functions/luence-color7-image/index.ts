import {createClient} from 'npm:@supabase/supabase-js@2.49.4';
import {normalizeImage} from './normalize.ts';
const cors={'Access-Control-Allow-Origin':'https://vyzo-studio.github.io','Access-Control-Allow-Headers':'authorization, apikey, x-client-info, content-type','Access-Control-Allow-Methods':'POST, OPTIONS','Vary':'Origin','Cache-Control':'no-store'};
const json=(data:unknown,status=200)=>new Response(JSON.stringify(data),{status,headers:{...cors,'Content-Type':'application/json'}});
Deno.serve(async(req:Request)=>{
 if(req.method==='OPTIONS')return new Response(null,{status:204,headers:cors});
 if(req.method!=='POST')return json({error:'Método inválido.'},405);
 const token=req.headers.get('Authorization')||'';
 if(!token.startsWith('Bearer '))return json({error:'Autenticação obrigatória.'},401);
 try{
 const url=Deno.env.get('SUPABASE_URL')!,anon=Deno.env.get('SUPABASE_ANON_KEY')!,service=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
 const caller=createClient(url,anon,{global:{headers:{Authorization:token}},auth:{persistSession:false,autoRefreshToken:false}});
 const {data:identity,error:authError}=await caller.auth.getUser(token.slice(7));
 if(authError||!identity.user)return json({error:'Sessão inválida.'},401);
 const {data:allowed,error:denied}=await caller.rpc('luence_portfolio_upload_allowed');
 if(denied||allowed!==true)return json({error:'Acesso administrativo obrigatório.'},403);
 if(req.headers.get('Content-Type')?.split(';')[0]!=='image/jpeg')return json({error:'Formato inválido.'},415);
 const reader=req.body?.getReader();if(!reader)return json({error:'Imagem obrigatória.'},400);
 const chunks:Uint8Array[]=[];let size=0;
 while(true){const {done,value}=await reader.read();if(done)break;size+=value.length;if(size>2000000){await reader.cancel();return json({error:'Imagem excede 2 MB.'},413)}chunks.push(value)}
 const input=new Uint8Array(size);let at=0;for(const c of chunks){input.set(c,at);at+=c.length}
 let out;try{out=normalizeImage(input)}catch{return json({error:'Imagem inválida ou acima dos limites de resolução.'},422)}
 let binary='';for(let i=0;i<out.bytes.length;i+=8192)binary+=String.fromCharCode(...out.bytes.subarray(i,i+8192));
 const db=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
 const {data,error}=await db.rpc('luence_color7_store_image',{p_actor:identity.user.id,p_jpeg:btoa(binary),p_width:out.width,p_height:out.height});
 if(error)return json({error:'Não foi possível armazenar a imagem.'},400);
 return json({id:data,width:out.width,height:out.height});
 }catch{return json({error:'Falha no processamento da imagem.'},500)}
});