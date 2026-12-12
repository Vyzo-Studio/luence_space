
import {uploadMedia,privateMedia} from './api.mjs?v=agenda-20261212';
export async function prepareImage(file){
 if(!(file instanceof File)||!['image/jpeg','image/png'].includes(file.type)||file.size>12*1024*1024)throw new Error('Use uma imagem JPEG ou PNG de até 12 MB.');
 const head=new Uint8Array(await file.slice(0,8).arrayBuffer());const png=[137,80,78,71,13,10,26,10].every((b,i)=>head[i]===b),jpg=head[0]===255&&head[1]===216;if(!png&&!jpg)throw new Error('Assinatura de arquivo inválida.');
 const img=await createImageBitmap(file);try{if(img.width*img.height>40000000||img.width>10000||img.height>10000)throw new Error('Dimensões muito grandes.');const render=async size=>{const scale=Math.min(1,size/Math.max(img.width,img.height)),c=document.createElement('canvas');c.width=Math.max(1,Math.round(img.width*scale));c.height=Math.max(1,Math.round(img.height*scale));const ctx=c.getContext('2d');ctx.fillStyle='#fffdfa';ctx.fillRect(0,0,c.width,c.height);ctx.drawImage(img,0,0,c.width,c.height);return new Promise((resolve,reject)=>c.toBlob(b=>b?resolve(b):reject(new Error('Falha ao otimizar imagem.')),'image/jpeg',size>600?.84:.78))};return {image:await render(1600),thumb:await render(480)}}finally{img.close()}
}
export async function sendImage(kind,meta,file){const {image,thumb}=await prepareImage(file);return uploadMedia(kind,meta,file,image,thumb)}
export async function previewImage(id,container){const blob=await privateMedia(id);const url=URL.createObjectURL(blob);const img=document.createElement('img');img.src=url;img.alt='Prévia privada';img.onload=()=>URL.revokeObjectURL(url);container.replaceChildren(img)}
