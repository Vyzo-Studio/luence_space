import jpeg from 'npm:jpeg-js@0.4.4';
export function normalizeImage(bytes:Uint8Array){
 if(bytes.length<4||bytes.length>2000000||bytes[0]!==255||bytes[1]!==216||bytes[2]!==255)throw Error('Envie um JPEG válido de até 2 MB.');
 const decoded=jpeg.decode(bytes,{useTArray:true,formatAsRGBA:true,tolerantDecoding:false,maxResolutionInMP:3,maxMemoryUsageInMB:64});
 if(decoded.width<1||decoded.height<1||decoded.width>1600||decoded.height>1600)throw Error('Dimensões inválidas (máximo 1600 px).');
 let encoded=jpeg.encode(decoded,84).data;
 for(const quality of [72,60,48,36]){if(encoded.length<=350000)break;encoded=jpeg.encode(decoded,quality).data}
 if(encoded.length>350000)throw Error('Imagem muito detalhada. Reduza o tamanho.');
 return {bytes:encoded,width:decoded.width,height:decoded.height};
}