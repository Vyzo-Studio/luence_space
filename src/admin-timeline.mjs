// A common clock axis for all days. The database supplies actual eligible starts;
// the graphic never calculates bookability or substitutes for server validation.
const mins=t=>{const [h,m]=String(t??'').split(':').map(Number);return Number.isFinite(h)&&Number.isFinite(m)&&h>=0&&h<=24&&m>=0&&m<60&&(h<24||m===0)?h*60+m:null};
const interval=(r,kind,label)=>{
 const start=mins(r.start_time),end=mins(r.end_time);
 return start!==null&&end!==null&&start<end?{start,end,kind,label}:null
};
export function timelineData(days,schedule){
 const rows=days.map(d=>{
  const closed=d.state==='closed';
  const work=closed?[]:(d.windows||[]).map(r=>interval(r,'work','Jornada')).filter(Boolean);
  const pauses=closed?[]:[...(d.breaks||[]),...(d.exceptions||[]).filter(r=>r.kind==='block')].map(r=>interval(r,'pause','Pausa ou bloqueio')).filter(Boolean);
  const occupied=(d.bookings||[]).filter(r=>['held','pending','confirmed','completed'].includes(r.status)).map(r=>interval(r,'occupied',r.service_name||'Atendimento')).filter(Boolean);
  const slots=(d.slots||[]).map(mins).filter(v=>v!==null);
  return {day:d.day,closed,work,pauses,occupied,slots}
 });
 const range=rows.flatMap(r=>[...r.work,...r.pauses,...r.occupied]).filter(r=>r.end-r.start<1440);
 const fallbackStart=mins(schedule?.start_time)??480,fallbackEnd=mins(schedule?.end_time)??1110;
 const start=Math.max(0,Math.floor(Math.min(fallbackStart,...range.map(r=>r.start))/60)*60);
 const end=Math.min(1440,Math.ceil(Math.max(fallbackEnd,...range.map(r=>r.end),start+60)/60)*60);
 return {rows,start,end}
}
export const timelineTime=m=>String(Math.floor(m/60)).padStart(2,'0')+':'+String(m%60).padStart(2,'0');
