export const $=(s,r=document)=>r.querySelector(s);
export const esc=v=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
export const money=n=>Number.isSafeInteger(n)?new Intl.NumberFormat('pt-BR',{style:'currency',currency:'BRL'}).format(n/100):'Não informado';
export const dayLabel=d=>/^\d{4}-\d{2}-\d{2}$/.test(d||'')?d.split('-').reverse().join('/'):esc(d||'');
export function today(){const parts=Object.fromEntries(new Intl.DateTimeFormat('en-CA',{timeZone:'America/Sao_Paulo',year:'numeric',month:'2-digit',day:'2-digit'}).formatToParts(new Date()).map(p=>[p.type,p.value]));return parts.year+'-'+parts.month+'-'+parts.day}
export function theme(){document.querySelectorAll('.theme-toggle').forEach(b=>b.addEventListener('click',()=>{const next=document.documentElement.dataset.theme==='dark'?'light':'dark';document.documentElement.dataset.theme=next;try{localStorage.setItem('luence.theme',next)}catch{}}))}
export function notice(el,message,error=false){if(!el)return;el.textContent=message;el.className='notice'+(error?' error':'');el.hidden=!message;el.setAttribute('role',error?'alert':'status')}
export function bindForm(form,fn){if(!form)return;form.addEventListener('submit',async e=>{e.preventDefault();const submit=form.querySelector('[type=submit]');const status=form.querySelector('[data-status]');if(submit?.disabled)return;if(submit)submit.disabled=true;notice(status,'Processando…');try{await fn(Object.fromEntries(new FormData(form)),form,status)}catch(e){notice(status,e.message||'Operação não concluída.',true)}finally{if(submit)submit.disabled=false}})}
export const field=(label,name,type='text',extra='')=>'<label>'+esc(label)+'<input name="'+esc(name)+'" type="'+esc(type)+'" required '+extra+'></label>';
export const area=(label,name)=>'<label>'+esc(label)+'<textarea name="'+esc(name)+'"></textarea></label>';
export const formStatus='<p data-status class="notice" hidden></p>';
export const button=(label,cls='primary')=>'<button type="submit" class="'+cls+'">'+esc(label)+'</button>';
export function heading(kicker,title,copy=''){return '<p class="eyebrow">'+esc(kicker)+'</p><h1>'+esc(title)+'</h1>'+(copy?'<p class="muted">'+esc(copy)+'</p>':'')}
export function empty(text){return '<p class="notice">'+esc(text)+'</p>'}
export function setNav(route){document.querySelectorAll('nav a').forEach(a=>{const active=a.getAttribute('href')==='#'+route||(route.startsWith('conta/')&&a.getAttribute('href')==='#conta')||(route.startsWith('portfolio/')&&a.getAttribute('href')==='#portfolio');active?a.setAttribute('aria-current','page'):a.removeAttribute('aria-current')})}
export function safePhoto(url){try{const u=new URL(url);return u.protocol==='https:'&&(u.hostname==='ftczbzgpezammxnjtyri.supabase.co'||(u.origin==='https://vyzo-studio.github.io'&&/^\/luence_space\/assets\/(?:look-0[1-8]|new-(?:0[1-9]|1[1-689]))\.webp$/.test(u.pathname)))?u.href:null}catch{return null}}
export function calendar(el,selected,onSelect,{min=today(),max=null,getStates=null,hideNative=false,availableOnly=false}={}){
 if(!el)return;
 const labels={available:'Disponível',closed:'Fechado',full:'Sem horários',past:'Data passada',unavailable:'Indisponível',loading:'Consultando',error:'Erro de consulta'};
 let month=selected.slice(0,7)+'-01',seq=0,states=new Map(),refreshStates=()=>Promise.resolve();
 const allowed=d=>!!d&&d>=min&&(!max||d<=max);
 function draw(){
  ++seq;states=new Map();
  const date=new Date(month+'T12:00:00Z'),year=date.getUTCFullYear(),m=date.getUTCMonth(),first=new Date(Date.UTC(year,m,1)).getUTCDay(),days=new Date(Date.UTC(year,m+1,0)).getUTCDate();
  const before=new Date(Date.UTC(year,m-1,1)).toISOString().slice(0,7),after=new Date(Date.UTC(year,m+1,1)).toISOString().slice(0,7);
  el.innerHTML='<div class="row spread"><button class="quiet" type="button" data-prev aria-label="Mês anterior" '+(before<min.slice(0,7)?'disabled':'')+'>‹</button><strong>'+esc(new Intl.DateTimeFormat('pt-BR',{month:'long',year:'numeric',timeZone:'UTC'}).format(date))+'</strong><button class="quiet" type="button" data-next aria-label="Próximo mês" '+(max&&after>max.slice(0,7)?'disabled':'')+'>›</button></div><div class="row"><button class="quiet" type="button" data-today>Hoje</button></div><div class="calendar">'+['D','S','T','Q','Q','S','S'].map(d=>'<span class="dow">'+d+'</span>').join('')+'<span></span>'.repeat(first)+Array.from({length:days},(_,i)=>{const d=month.slice(0,7)+'-'+String(i+1).padStart(2,'0');return '<button type="button" class="day" data-date="'+d+'" aria-label="'+dayLabel(d)+'" aria-pressed="'+(d===selected)+'" '+(!allowed(d)||availableOnly&&getStates?'disabled':'')+'>'+(i+1)+'</button>'}).join('')+'</div><p data-calendar-status class="muted" aria-live="polite"></p><label>Selecionar data<input type="date" data-native min="'+esc(min)+'" '+(max?'max="'+esc(max)+'"':'')+' value="'+esc(selected)+'"></label>';
  const status=$('[data-calendar-status]',el),native=$('[data-native]',el);
  if(hideNative)native.closest('label').hidden=true;
  const apply=(b,state)=>{b.dataset.state=state;b.setAttribute('aria-label',dayLabel(b.dataset.date)+' · '+(labels[state]||labels.unavailable));b.disabled=!allowed(b.dataset.date)||(availableOnly&&state!=='available')};
  refreshStates=async(quiet=false)=>{
   if(!getStates||!el.isConnected)return;
   const current=++seq,requestedMonth=month;
   if(!quiet){status.textContent='Consultando disponibilidade no servidor…';el.querySelectorAll('[data-date]').forEach(b=>apply(b,'loading'))}
   try{
    const rows=await getStates(requestedMonth);
    if(current!==seq||!el.isConnected)return;
    if(!Array.isArray(rows))throw new Error('Resposta inválida');
    states=new Map(rows.map(r=>[r.day,r.state]));
    for(const b of el.querySelectorAll('[data-date]'))apply(b,states.get(b.dataset.date)||'unavailable');
    status.textContent=rows.length?'':'Nenhuma disponibilidade confirmada para este mês.';
   }catch(e){
    if(current!==seq||!el.isConnected)return;
    status.textContent='Não foi possível consultar a agenda. Tente novamente.';
    el.querySelectorAll('[data-date]').forEach(b=>apply(b,'error'));
    const retry=document.createElement('button');retry.type='button';retry.className='quiet';retry.textContent='Tentar novamente';retry.onclick=()=>refreshStates();status.append(' ',retry)
   }
  };
  refreshStates();
  const move=n=>{month=new Date(Date.UTC(year,m+n,1)).toISOString().slice(0,10);draw()};
  $('[data-prev]',el).onclick=()=>move(-1);$('[data-next]',el).onclick=()=>move(1);
  $('[data-today]',el).onclick=()=>{const d=today();if(!allowed(d))return;month=d.slice(0,7)+'-01';draw()};
  const select=d=>{if(!allowed(d)||availableOnly&&getStates&&states.get(d)!=='available')return;selected=d;month=d.slice(0,7)+'-01';draw();onSelect(d)};
  el.querySelectorAll('[data-date]').forEach(b=>b.onclick=()=>select(b.dataset.date));native.onchange=e=>select(e.target.value)
 }
 draw();return {refresh:()=>refreshStates(true),dispose:()=>{++seq;refreshStates=()=>Promise.resolve()}}
}
export function showRecords(rows,render,emptyText='Nenhum registro disponível.'){return Array.isArray(rows)&&rows.length?rows.map(r=>'<div class="record">'+render(r)+'</div>').join(''):empty(emptyText)}
export function route(){try{return decodeURIComponent(location.hash.slice(1)||'inicio').split('?')[0]}catch{return 'inicio'}}

const icons={portfolio:'<rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="8" cy="9" r="1.5"/><path d="m3 17 5-5 4 4 4-5 5 6"/>',inicio:'<path d="M3 10 12 3l9 7v10H3z"/><path d="M9 20v-7h6v7"/>',servicos:'<path d="m5 16 10-10 4 4-10 10H5z"/><path d="m13 8 4 4M4 4v5M2 6h4"/>',agendar:'<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M7 3v4m10-4v4M3 10h18m-12 5h6"/>',conta:'<circle cx="12" cy="8" r="4"/><path d="M4 21v-2a8 8 0 0 1 16 0v2"/>',hoje:'<rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><rect x="14" y="14" width="7" height="7" rx="1"/>',agenda:'<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M7 3v4m10-4v4M3 10h18"/>',clientes:'<circle cx="10" cy="7" r="4"/><path d="M2 21v-2a8 8 0 0 1 16 0v2M18 3a4 4 0 0 1 0 8m2 3a6 6 0 0 1 2 5"/>',planos:'<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M3 10h18m-13 5h4"/>',mais:'<circle cx="5" cy="12" r="1"/><circle cx="12" cy="12" r="1"/><circle cx="19" cy="12" r="1"/>'};
export function navIcon(id){return icons[id]?'<svg viewBox="0 0 24 24" aria-hidden="true">'+icons[id]+'</svg>':''}
export function enhanceNav(selector){document.querySelectorAll(selector).forEach(a=>{const id=a.getAttribute('href').slice(1);if(a.querySelector('svg'))return;const label=a.textContent; a.innerHTML=navIcon(id)+'<span>'+esc(label)+'</span>'})}
export function statusText(s){return ({held:'Reserva temporária',pending:'Pendente',confirmed:'Confirmado',completed:'Concluído',cancelled:'Cancelado',no_show:'Ausência',expired:'Expirado',open:'Aberto',closed:'Encerrado'}[s]||s)}
