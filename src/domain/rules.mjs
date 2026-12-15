// Pure domain functions. Server transactions and authorization remain mandatory.
function cents(n, label="valor", min=0) {if(!Number.isSafeInteger(n)||n<min)throw new RangeError(label+" inválido");return n}

function safeSum(a,b){return cents(a+b,"total")}

function dayNumber(iso){if(typeof iso!=="string"||!/^\d{4}-\d{2}-\d{2}$/.test(iso))throw new TypeError("Data ISO inválida");const t=Date.parse(iso+"T00:00:00.000Z");if(!Number.isFinite(t)||new Date(t).toISOString().slice(0,10)!==iso)throw new RangeError("Data inexistente");return t/86400000}

function validWindow(w){if(!Array.isArray(w)||w.length!==2||!w.every(Number.isInteger)||w[0]<0||w[1]>1440||w[0]>=w[1])throw new RangeError("Intervalo inválido");return [w[0],w[1]]}

function mergeWindows(windows){const sorted=windows.map(validWindow).sort((a,b)=>a[0]-b[0]||a[1]-b[1]);const out=[];for(const w of sorted){const last=out[out.length-1];if(last&&w[0]<=last[1])last[1]=Math.max(last[1],w[1]);else out.push(w)}return out}

function subtractWindows(windows,blocks){let result=mergeWindows(windows);for(const [start,end] of mergeWindows(blocks)){result=result.flatMap(([a,b])=>{if(end<=a||start>=b)return [[a,b]];const pieces=[];if(a<start)pieces.push([a,start]);if(end<b)pieces.push([end,b]);return pieces})}return result}

export function quotePlan(rows, packageDiscount=0) {
  if(!Array.isArray(rows)||!rows.length)throw new RangeError("Informe ao menos um serviço");
  cents(packageDiscount,"desconto");
  let catalogTotal=0,negotiatedSubtotal=0;
  const lines=rows.map(row=>{
    if(typeof row.serviceId!=="string"||!row.serviceId.trim())throw new TypeError("Serviço inválido");
    const quantity=cents(row.quantity,"quantidade",1),catalogUnit=cents(row.catalogUnit,"preço de catálogo",1),unit=cents(row.unit,"preço negociado",1);
    if(unit>catalogUnit)throw new RangeError("Preço acima do catálogo exige política aprovada");
    const original=cents(quantity*catalogUnit,"subtotal original"),subtotal=cents(quantity*unit,"subtotal");
    catalogTotal=safeSum(catalogTotal,original);negotiatedSubtotal=safeSum(negotiatedSubtotal,subtotal);
    return {serviceId:row.serviceId,quantity,catalogUnit,unit,original,subtotal,unitDiscount:catalogUnit-unit,discount:original-subtotal};
  });
  if(packageDiscount>=negotiatedSubtotal)throw new RangeError("Desconto de pacote não pode zerar o contrato");
  return {lines,catalogTotal,negotiatedSubtotal,negotiatedDiscount:catalogTotal-negotiatedSubtotal,packageDiscount,final:negotiatedSubtotal-packageDiscount};
}

export function receiptBalance(agreed,receipts) {
  cents(agreed,"total acordado",1);
  if(!Array.isArray(receipts))throw new TypeError("Recibos inválidos");
  const seen=new Set();let received=0;
  for(const r of receipts){if(typeof r.id!=="string"||!r.id||seen.has(r.id))throw new Error("Identificador de recibo ausente ou duplicado");seen.add(r.id);cents(r.amount,"valor do recibo",1);if(!["cash","pix","card"].includes(r.method))throw new Error("Método inválido");received=safeSum(received,r.amount)}
  if(received>agreed)throw new RangeError("Recebimento acima do saldo; troco é separado");
  return {agreed,received,balance:agreed-received,fullyPaid:received===agreed};
}

export function cashChange(amountDue,tendered){cents(amountDue,"valor devido",1);cents(tendered,"valor entregue");if(tendered<amountDue)throw new RangeError("Dinheiro insuficiente");return tendered-amountDue}

export function isRegularDay(date,anchor){return (dayNumber(date)-dayNumber(anchor))%2===0}

export function availableStarts({date,anchor,regular,openings=[],blocks=[],occupied=[],closed=false,duration,buffer=0,step,earliest=0}){
  const regularDay=isRegularDay(date,anchor);
  if(!Number.isInteger(duration)||duration<=0||duration>1440)throw new RangeError("Duração não confirmada");
  if(!Number.isInteger(step)||step<=0||step>1440||!Number.isInteger(buffer)||buffer<0||buffer>1440||!Number.isInteger(earliest)||earliest<0||earliest>1440)throw new RangeError("Configuração inválida");
  if(typeof closed!=="boolean")throw new TypeError("Fechamento inválido");
  const windows=subtractWindows([...(regularDay?regular:[]),...openings],[...blocks,...occupied]);
  if(closed)return [];
  const starts=[];for(const [a,b] of windows)for(let m=Math.ceil(Math.max(a,earliest)/step)*step;m+duration+buffer<=b;m+=step)starts.push(m);
  return starts;
}

export function normalizeBrazilPhone(value){if(typeof value!=="string"||!/^[+\d()\s-]+$/.test(value))throw new TypeError("Telefone inválido");let digits=value.replace(/\D/g,"");if((digits.length===12||digits.length===13)&&digits.startsWith("55"))digits=digits.slice(2);const ddd=new Set("11 12 13 14 15 16 17 18 19 21 22 24 27 28 31 32 33 34 35 37 38 41 42 43 44 45 46 47 48 49 51 53 54 55 61 62 63 64 65 66 67 68 69 71 73 74 75 77 79 81 82 83 84 85 86 87 88 89 91 92 93 94 95 96 97 98 99".split(" "));if(!ddd.has(digits.slice(0,2))||!/^\d{2}(?:9\d{8}|[2-5]\d{7})$/.test(digits))throw new RangeError("Telefone brasileiro inválido");return "+55"+digits}

export function passwordChecks(value){const s=typeof value==="string"?value:"";return {length:[...s].length>=8,upper:/[A-Z]/.test(s),lower:/[a-z]/.test(s),number:/[0-9]/.test(s),symbol:/[!@#$%^&*()_+\-=[\]{};':"\\|,.<>/?`~]/.test(s)}}

export function summarizeCredits(quantity,events){
  cents(quantity,"créditos adquiridos",1);
  let available=quantity,reserved=0,used=0,expired=0;const holds=new Map(),eventIds=new Set();
  for(const e of events){
    if(typeof e.id!=="string"||!e.id||eventIds.has(e.id))throw new Error("Evento duplicado ou inválido");
    eventIds.add(e.id);
    if(e.type==="expire"){const n=cents(e.quantity,"expiração",1);if(n>available)throw new Error("Saldo insuficiente");available-=n;expired+=n;continue}
    if(typeof e.bookingId!=="string"||!e.bookingId)throw new Error("Reserva inválida");
    const previous=holds.get(e.bookingId);
    if(e.type==="reserve"){if(available<1||previous!==undefined)throw new Error("Crédito indisponível ou reserva repetida");holds.set(e.bookingId,"reserved");available--;reserved++}
    else if(e.type==="release"||e.type==="consume"){if(previous!=="reserved")throw new Error("Reserva não disponível");holds.set(e.bookingId,e.type);reserved--;if(e.type==="release")available++;else used++}
    else throw new Error("Evento desconhecido");
  }
  return {purchased:quantity,available,reserved,used,expired};
}

export function isMonthlyWorkingDay(date,effective='2026-12-01'){dayNumber(date);dayNumber(effective);if(date<effective)return false;const [y,m,d]=date.split('-').map(Number),[ey,em]=effective.split('-').map(Number);return d%2===((y-ey)*12+m-em)%2}

// Presentation/validation helpers only. The server decides slot availability and identity.
export function normalizeEmail(value){const s=String(value??'').trim().toLowerCase();if(s.length>254||! /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(s))throw new RangeError('Informe um e-mail válido.');return s}
export function appointmentEnd(start,duration){if(typeof start!=='string'||!/^\d{2}:\d{2}(?::\d{2})?$/.test(start)||!Number.isInteger(duration)||duration<=0)throw new RangeError('Duração ou horário inválido.');const [h,m]=start.split(':').map(Number);const end=h*60+m+duration;if(h>23||m>59||end>=1440)throw new RangeError('Atendimento fora do dia.');return String(Math.floor(end/60)).padStart(2,'0')+':'+String(end%60).padStart(2,'0')}
export function dateOffset(day,days){const n=dayNumber(day);if(!Number.isInteger(days))throw new RangeError('Intervalo inválido');return new Date((n+days)*86400000).toISOString().slice(0,10)}

export function normalizeMobilePhone(value){const normalized=normalizeBrazilPhone(value);if(!/^\+55\d{2}9\d{8}$/.test(normalized))throw new RangeError('Informe um celular brasileiro com DDD.');return normalized}
