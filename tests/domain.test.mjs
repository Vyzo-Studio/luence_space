import * as api from '../src/domain/rules.mjs';
function runCases(api){
  const {quotePlan,receiptBalance,cashChange,isRegularDay,availableStarts,normalizeBrazilPhone,passwordChecks,summarizeCredits}=api;
  let passed=0;const cases=[];
  function check(name,fn){try{fn();passed++;cases.push({name,status:"PASS"})}catch(e){cases.push({name,status:"FAIL",error:String(e)});}}
  function eq(a,b){if(JSON.stringify(a)!==JSON.stringify(b))throw new Error("Esperado "+JSON.stringify(b)+"; obtido "+JSON.stringify(a))}
  function rejects(fn){let ok=false;try{fn()}catch{ok=true}if(!ok)throw new Error("Esperava rejeição")}
  const rows=[{serviceId:"alongamento",quantity:2,catalogUnit:8500,unit:7000},{serviceId:"banho",quantity:2,catalogUnit:7500,unit:6500}];
  const cal={date:"2026-12-31",anchor:"2026-12-31",regular:[[480,720]],duration:60,step:30};
  check("PLAN: caso exato R$260",()=>{const q=quotePlan(rows,1000);eq([q.catalogTotal,q.negotiatedSubtotal,q.negotiatedDiscount,q.final],[32000,27000,5000,26000])});
  check("PLAN: restauração de catálogo",()=>eq(quotePlan(rows.map(r=>({...r,unit:r.catalogUnit}))).final,32000));
  check("FIN: avulso negociado R$70",()=>eq(quotePlan([rows[0]].map(r=>({...r,quantity:1}))).final,7000));
  check("PLAN: rejeita acima do catálogo",()=>rejects(()=>quotePlan([{...rows[0],unit:8501}])));
  check("PLAN: rejeita zero",()=>rejects(()=>quotePlan([{...rows[0],unit:0}])));
  check("PLAN: rejeita centavos fracionários",()=>rejects(()=>quotePlan([{...rows[0],unit:7000.1}])));
  check("PLAN: desconto não zera contrato",()=>rejects(()=>quotePlan(rows,27000)));
  check("PLAN: rejeita overflow",()=>rejects(()=>quotePlan([{...rows[0],quantity:Number.MAX_SAFE_INTEGER}])));
  check("FIN: pagamento parcial não libera",()=>eq(receiptBalance(26000,[{id:"1",method:"pix",amount:10000}]),{agreed:26000,received:10000,balance:16000,fullyPaid:false}));
  check("FIN: integral com dois recibos",()=>eq(receiptBalance(26000,[{id:"1",method:"pix",amount:10000},{id:"2",method:"cash",amount:16000}]).fullyPaid,true));
  check("FIN: rejeita recibo duplicado",()=>rejects(()=>receiptBalance(26000,[{id:"1",method:"pix",amount:10000},{id:"1",method:"pix",amount:10000}])));
  check("FIN: rejeita sobrepagamento",()=>rejects(()=>receiptBalance(7000,[{id:"1",method:"cash",amount:8000}])));
  check("FIN: troco separado",()=>eq(cashChange(7000,10000),3000));
  check("CAL: virada de ano",()=>eq([isRegularDay("2026-12-31",cal.anchor),isRegularDay("2027-01-01",cal.anchor),isRegularDay("2027-01-02",cal.anchor)],[true,false,true]));
  check("CAL: ano bissexto",()=>eq(isRegularDay("2028-03-01","2028-02-28"),true));
  check("CAL: rejeita data impossível",()=>rejects(()=>isRegularDay("2026-02-30",cal.anchor)));
  check("CAL: bloqueio e ocupação com limites adjacentes",()=>eq(availableStarts({...cal,blocks:[[540,570]],occupied:[[630,660]]}),[480,570,660]));
  check("CAL: fechamento integral vence abertura",()=>eq(availableStarts({...cal,openings:[[720,900]],closed:true}),[]));
  check("CAL: dia fechado sem abertura",()=>eq(availableStarts({...cal,date:"2027-01-01"}),[]));
  check("CAL: abertura manual em folga",()=>eq(availableStarts({...cal,date:"2027-01-01",openings:[[600,690]]}),[600,630]));
  check("CAL: bloqueio retirado não abre folga",()=>eq(availableStarts({...cal,date:"2027-01-01",blocks:[]}),[]));
  check("CAL: duração ausente bloqueia",()=>rejects(()=>availableStarts({...cal,duration:null})));
  check("CAL: buffer e limite mínimo",()=>eq(availableStarts({...cal,buffer:30,earliest:511}),[540,570,600,630]));
  check("AUTH: telefone normalizado",()=>eq(normalizeBrazilPhone("(61) 99999-1234"),"+5561999991234"));
  check("AUTH: rejeita DDD inexistente",()=>rejects(()=>normalizeBrazilPhone("00999991234")));
  check("AUTH: requisitos da senha",()=>eq(passwordChecks("Aa12345!"),{length:true,upper:true,lower:true,number:true,symbol:true}));
  check("CREDIT: reserva e consumo",()=>eq(summarizeCredits(2,[{id:"a",bookingId:"b",type:"reserve"},{id:"c",bookingId:"b",type:"consume"}]),{purchased:2,available:1,reserved:0,used:1,expired:0}));
  check("CREDIT: cancelamento devolve",()=>eq(summarizeCredits(1,[{id:"a",bookingId:"b",type:"reserve"},{id:"c",bookingId:"b",type:"release"}]).available,1));
  check("CREDIT: bloqueia uso duplo",()=>rejects(()=>summarizeCredits(1,[{id:"a",bookingId:"b",type:"reserve"},{id:"c",bookingId:"b",type:"consume"},{id:"d",bookingId:"b",type:"consume"}])));
  check("CREDIT: bloqueia última reserva duplicada",()=>rejects(()=>summarizeCredits(1,[{id:"a",bookingId:"b",type:"reserve"},{id:"c",bookingId:"d",type:"reserve"}])));
  check("CREDIT: expiração não alcança reservados",()=>rejects(()=>summarizeCredits(1,[{id:"a",bookingId:"b",type:"reserve"},{id:"c",type:"expire",quantity:1}])));
  return {passed,total:cases.length,cases};
}
const outcome=runCases(api);
for(const c of outcome.cases) console.log(c.status+' '+c.name+(c.error?' '+c.error:''));
console.log(outcome.passed+'/'+outcome.total);
if(outcome.passed!==outcome.total) process.exitCode=1;
