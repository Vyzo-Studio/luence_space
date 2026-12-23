import {normalizeEmail,passwordChecks} from './domain/rules.mjs?v=phase02-auth-20261215';
import {config} from './config.mjs?v=auth21-20261216';
const KEY='luence.session.v1.'+config.url;let session=null,refreshing=null;
let storageAvailable=true;function readSession(){if(!storageAvailable)return session;try{return JSON.parse(localStorage.getItem(KEY)||'null')}catch{storageAvailable=false;return session}}
session=readSession();
const LOCK=KEY+'.refresh';
function withSessionLock(fn){return globalThis.navigator?.locks?.request?globalThis.navigator.locks.request(LOCK,{mode:'exclusive'},fn):fn()}
function refreshLocal(){session=readSession();return session}
function sameSession(a,b){return a?.refresh_token===b?.refresh_token&&a?.access_token===b?.access_token}
export class ApiError extends Error{constructor(message,status=0){super(message);this.status=status}}
export const configured=Boolean(/^https:\/\/[a-z0-9-]+\.supabase\.co$/.test(config.url)&&/^sb_publishable_/.test(config.publishableKey));
export const operational=configured&&(config.accountEnabled??config.writesEnabled);
export const adminOperational=configured&&(config.adminEnabled??config.writesEnabled);
export const signupOperational=operational&&config.writesEnabled===true&&config.signupEnabled===true;
export const adminRecoveryOperational=adminOperational&&config.writesEnabled===true&&config.adminRecoveryEnabled===true;
export const recoveryOperational=operational&&config.writesEnabled===true&&config.recoveryEnabled===true;
function store(s){session=s;try{s?localStorage.setItem(KEY,JSON.stringify(s)):localStorage.removeItem(KEY)}catch{storageAvailable=false}}
addEventListener('storage',e=>{if(e.key===KEY){try{session=JSON.parse(e.newValue||'null')}catch{session=null}dispatchEvent(new Event('luence-session'))}});
async function request(path,{method='GET',body,token,write=false,headers={}}={}){
 if(!configured)throw new ApiError('Ambiente ainda não configurado para acesso ao servidor.');
 if(write&&!config.writesEnabled)throw new ApiError('Operação indisponível até a homologação do ambiente.');
 const h={apikey:config.publishableKey,...headers};if(token)h.Authorization='Bearer '+token;if(body!==undefined)h['Content-Type']='application/json';
 let response;try{response=await fetch(config.url+path,{method,headers:h,body:body===undefined?undefined:JSON.stringify(body),cache:'no-store',credentials:'omit',signal:AbortSignal.timeout(15000)})}catch{throw new ApiError('Não foi possível conectar. Tente novamente.')}
 if(!response.ok){let code='',detail='';try{const err=await response.json();code=err.error_code||err.code||'';detail=err.message||''}catch{}const messages={same_password:'Escolha uma senha diferente da anterior.',email_address_not_authorized:'O serviço de e-mail ainda não está disponível para este endereço.',signup_disabled:'Novos cadastros temporariamente indisponíveis.',otp_expired:'Código inválido ou expirado. Solicite outro código.',invalid_credentials:'E-mail ou senha inválidos.',email_not_confirmed:'E-mail ou senha inválidos, ou confirmação pendente.',weak_password:'A senha não atende à política de segurança do provedor.',over_email_send_rate_limit:'Muitas solicitações de e-mail. Aguarde antes de tentar novamente.',over_request_rate_limit:'Muitas tentativas. Aguarde e tente novamente.'};const specific={'Slot unavailable':'Horário indisponível. Escolha outro horário.','Booking changed':'Atendimento alterado. Atualize a agenda antes de remarcar.','Reconcile conflicting booking before modifying exception':'A exceção conflita com um atendimento. Resolva o conflito sem apagar a reserva.','Contact already exists; reconcile manually':'Telefone já cadastrado. Localize o cliente existente antes de continuar.','Absence only after appointment end':'A falta só pode ser registrada após o término do horário.','Absence policy for plan credits requires approval':'Falta em crédito de plano exige política comercial aprovada.','Verified customer and current intake required':'Cliente precisa ter conta confirmada e questionário vigente liberado.','Confirm business information first':'Confirme as informações comerciais antes de agendar.','Reconcile legacy bookings':'Reconcilie os agendamentos legados antes de agendar.','Reconcile legacy blocks':'Reconcilie os bloqueios legados antes de agendar.','Invalid payment fields':'Confira o método, valor e atendimento.','Payment request conflict':'Este registro já foi processado com outros dados. Atualize antes de repetir.'};const conflict=code==='23505'||response.status===409;throw new ApiError(specific[detail]||(conflict?'Conflito. Atualize os dados antes de tentar novamente.':messages[code]||(response.status===401?'Sessão ou credenciais inválidas.':response.status===403?'Acesso não autorizado.':response.status===429?'Muitas tentativas. Aguarde e tente novamente.':'Não foi possível concluir a operação.')),conflict?409:response.status)}
 const raw=await response.text();return raw?JSON.parse(raw):null
}
function accept(data){if(!data?.access_token||!data.refresh_token)throw new ApiError('Sessão não retornada pelo provedor.');store({access_token:data.access_token,refresh_token:data.refresh_token,expires_at:data.expires_at??Math.floor(Date.now()/1000)+(data.expires_in||3600)});return data.user}
async function token(){refreshLocal();if(!session)return null;if(session.expires_at>Date.now()/1000+60)return session.access_token;
 if(!refreshing)refreshing=Promise.resolve(withSessionLock(async()=>{
  const current=refreshLocal();if(!current)return null;if(current.expires_at>Date.now()/1000+60)return current.access_token;
  try{const data=await request('/auth/v1/token?grant_type=refresh_token',{method:'POST',body:{refresh_token:current.refresh_token}});
   const latest=refreshLocal();if(!sameSession(latest,current))return latest?.access_token??null;
   accept(data);return session.access_token
  }catch(e){const latest=refreshLocal();if(!sameSession(latest,current))return latest?.access_token??null;if(e.status===400||e.status===401)store(null);throw e}
 })).finally(()=>{refreshing=null});return refreshing}
export async function user(){const t=await token();if(!t)return null;try{return await request('/auth/v1/user',{token:t})}catch(e){if(e.status===401){await withSessionLock(()=>{if(refreshLocal()?.access_token===t)store(null)});return null}throw e}}
export async function login(email,password){return withSessionLock(async()=>accept(await request('/auth/v1/token?grant_type=password',{method:'POST',body:{email:normalizeEmail(email),password},write:true})))}
export async function signup(email,password,name,phone,first,last){if(!signupOperational)throw new ApiError('Cadastro aguardando validação do e-mail.');if(!Object.values(passwordChecks(password)).every(Boolean))throw new ApiError('Confira os requisitos da senha.');return request('/auth/v1/signup',{method:'POST',body:{email:normalizeEmail(email),password,data:{full_name:name,phone,first_name:first,last_name:last}},write:true})}
export async function verifyEmail(email,code){if(!signupOperational)throw new ApiError('Confirmação ainda não liberada.');if(!/^\d{6,10}$/.test(code))throw new ApiError('Informe o código numérico.');return withSessionLock(async()=>accept(await request('/auth/v1/verify',{method:'POST',body:{email:normalizeEmail(email),token:code,type:'signup'},write:true})))}
export async function recover(email,admin=false){if(!(admin?adminRecoveryOperational:recoveryOperational))throw new ApiError('Recuperação aguardando validação do e-mail.');await request('/auth/v1/recover',{method:'POST',body:{email:normalizeEmail(email)},write:true})}
// Recovery tokens remain in memory; never establish a persistent ordinary session.
let recoverySession=null;
export function abandonRecovery(){const current=recoverySession;recoverySession=null;if(current?.access_token)request('/auth/v1/logout?scope=local',{method:'POST',token:current.access_token}).catch(()=>{})}
export async function verifyRecovery(email,code,admin=false){if(!(admin?adminRecoveryOperational:recoveryOperational))throw new ApiError('Recuperação ainda não liberada.');if(!/^\d{6,10}$/.test(code))throw new ApiError('Informe o código numérico.');abandonRecovery();const data=await request('/auth/v1/verify',{method:'POST',body:{email:normalizeEmail(email),token:code,type:'recovery'},write:true});if(!data?.access_token)throw new ApiError('Código não confirmado pelo provedor.');recoverySession={access_token:data.access_token,expires_at:data.expires_at??Math.floor(Date.now()/1000)+(data.expires_in||3600)};return true}
export async function recoveryFactors(){const current=recoverySession;if(!current||current.expires_at<=Date.now()/1000)throw new ApiError('Valide um novo código de recuperação.');const u=await request('/auth/v1/user',{token:current.access_token});if(recoverySession!==current)throw new ApiError('Recuperação encerrada.');const verified=(u?.factors||[]).filter(f=>f.status==='verified');if(verified.length&&!verified.some(f=>f.factor_type==='totp'))throw new ApiError('Consulte o suporte para recuperar o acesso com o segundo fator cadastrado.');return verified.filter(f=>f.factor_type==='totp')}
export async function recoveryMfa(factor,code){const current=recoverySession;if(!current||current.expires_at<=Date.now()/1000||!/^\d{6}$/.test(code))throw new ApiError('Código ou sessão de recuperação inválida.');const id=encodeURIComponent(factor),challenge=await request('/auth/v1/factors/'+id+'/challenge',{method:'POST',token:current.access_token,body:{},write:true});if(recoverySession!==current)throw new ApiError('Recuperação encerrada.');const data=await request('/auth/v1/factors/'+id+'/verify',{method:'POST',token:current.access_token,body:{challenge_id:challenge.id,code},write:true});if(recoverySession!==current){if(data?.access_token)await request('/auth/v1/logout?scope=local',{method:'POST',token:data.access_token}).catch(()=>{});throw new ApiError('Recuperação encerrada.')}if(!data?.access_token)throw new ApiError('Segundo fator não confirmado.');recoverySession={access_token:data.access_token,expires_at:data.expires_at??Math.floor(Date.now()/1000)+(data.expires_in||3600)};}
export async function changePassword(password){if(!Object.values(passwordChecks(password)).every(Boolean))throw new ApiError('Confira os requisitos da senha.');const current=recoverySession;if(!current||current.expires_at<=Date.now()/1000)throw new ApiError('Valide um novo código de recuperação.');await request('/auth/v1/user',{method:'PUT',token:current.access_token,body:{password},write:true});recoverySession=null;try{await request('/auth/v1/logout?scope=global',{method:'POST',token:current.access_token})}catch(e){if(e.status!==401)throw e}}
export async function logout(scope='global'){
 const initial=refreshLocal();
 try{await token()}catch(error){
  await withSessionLock(()=>{if(sameSession(refreshLocal(),initial))store(null)});
  throw error;
 }
 return withSessionLock(async()=>{const current=refreshLocal();if(!current)return;try{if(current.access_token)await request('/auth/v1/logout?scope='+scope,{method:'POST',token:current.access_token})}finally{if(sameSession(refreshLocal(),current))store(null)}})}
export async function rpc(name,args={},write=false){if(config.publicApiReady===false)throw new ApiError('Integração de dados ainda não liberada.');if(!/^ls_[a-z_]+$/.test(name))throw new ApiError('Operação inválida.');return request('/rest/v1/rpc/'+name,{method:'POST',body:args,token:await token(),write})}
export async function catalog(){return rpc('ls_catalog')}
export const cmsDraftOperational=config.cmsDraftEnabled===true;
export const adminCMS=(action,payload={})=>rpc('ls_admin_cms',{p_action:action,p_payload:payload},action!=='read');
export async function content(){return rpc('ls_content')}
export async function account(){return rpc('ls_account')}
export async function adminAccess(){return rpc('ls_admin_access')}
export async function adminRead(section){return rpc('ls_admin_read',{p_section:section})}
export async function adminAction(action,payload){if(['booking_receipt','plan_receipt','expense','refund_plan'].includes(action))return rpc('ls_admin_payment',{p_action:action,p_payload:payload},true);return rpc('ls_admin_action',{p_action:action,p_payload:payload},true)}
export async function accountAction(action,payload){return rpc('ls_account_action',{p_action:action,p_payload:payload},true)}
export const extrasOperational=config.extraServicesEnabled===true;
export const extras=service=>extrasOperational?rpc('ls_extras',{p_service:service}):Promise.resolve([]);
export const adminExtras=()=>extrasOperational?rpc('ls_admin_extras'):Promise.resolve([]);
export const offlineLinkOperational=config.offlineLinkEnabled===true;
export const offlineLinkStatus=()=>offlineLinkOperational?rpc('ls_offline_link_status'):Promise.resolve({required:false});
export const offlineLinkClaim=code=>rpc('ls_offline_link_claim',{p_code:code},true);
export const adminOfflineLink=(id,action,email=null,verified=false)=>rpc('ls_admin_offline_link',{p_customer:id,p_action:action,p_email:email,p_verified:verified},true);
export const offlineIntakeOperational=config.offlineIntakeEnabled===true;
export const adminOfflineIntake=(id,action,payload={})=>rpc('ls_admin_offline_intake',{p_customer:id,p_action:action,p_payload:payload},action!=='read');
export const bookingRefundOperational=config.bookingRefundEnabled===true;
export const adminBookingRefunds=id=>bookingRefundOperational?rpc('ls_admin_booking_refunds',{p_booking:id}):Promise.resolve([]);
export const bookingRefund=(id,amount,method,reason,request,confirmed)=>rpc('ls_admin_booking_refund',{p_booking:id,p_amount:amount,p_method:method,p_reason:reason,p_request:request,p_confirmed:confirmed},true);
export const customerBookingRefunds=()=>bookingRefundOperational?rpc('ls_customer_booking_refunds'):Promise.resolve([]);
export const priceAdjustmentOperational=config.priceAdjustmentEnabled===true;
export const adminPriceHistory=id=>priceAdjustmentOperational?rpc('ls_admin_price_history',{p_booking:id}):Promise.resolve([]);
export const adminAdjustPrice=(id,expected,price,reason,request)=>rpc('ls_admin_adjust_price',{p_booking:id,p_expected:expected,p_price:price,p_reason:reason,p_request:request},true);
export const serviceUploadOperational=config.serviceUploadEnabled===true;
export const adminServiceAssetRemove=service=>rpc('ls_admin_service_asset_remove',{p_service:service},true);
export const serviceMediaOperational=config.serviceMediaEnabled===true;
export const adminServiceMedia=()=>serviceMediaOperational?rpc('ls_admin_service_media'):Promise.resolve({assignments:[],portfolio:[]});
export const adminServiceMediaSave=(service,look,alt)=>rpc('ls_admin_service_media_save',{p_service:service,p_look:look,p_alt:alt},true);
export const adminExtraSave=payload=>rpc('ls_admin_extra_save',{p_payload:payload},true);
export async function slots(service,date,ids=[],booking=null){return extrasOperational&&(ids.length||booking)?rpc('ls_extra_slots',{p_service:service,p_day:date,p_extra_ids:ids,p_booking:booking}):rpc('ls_slots',{p_service:service,p_day:date})}
export async function booking(payload){return rpc('ls_book',{p_payload:payload},true)}

export async function mfaFactors(){const u=await user();return (u?.factors||[]).filter(f=>f.status==='verified'&&f.factor_type==='totp')}
export async function mfaVerify(factor,code){await token();return withSessionLock(async()=>{const current=refreshLocal();if(!current)throw new ApiError('Sessão necessária.');const t=current.access_token,id=encodeURIComponent(factor);const challenge=await request('/auth/v1/factors/'+id+'/challenge',{method:'POST',token:t,body:{},write:true});const result=await request('/auth/v1/factors/'+id+'/verify',{method:'POST',token:t,body:{challenge_id:challenge.id,code},write:true});if(!sameSession(refreshLocal(),current))throw new ApiError('Sessão alterada. Entre novamente.');return accept(result)})}

export async function hold(payload){return rpc('ls_hold',{p_payload:payload},true)}
export async function confirmHold(payload){return rpc('ls_confirm_hold',{p_payload:payload},true)}
export async function releaseHold(id){return rpc('ls_release_hold',{p_id:id},true)}

export async function uploadMedia(kind,meta,original,image,thumb){
 if(!configured||!config.writesEnabled)throw new ApiError('Envio de mídia ainda não homologado.');
 const t=await token();if(!t)throw new ApiError('Entre na sua conta.');
 const body=new FormData();body.append('kind',kind);body.append('meta',JSON.stringify(meta));body.append('original',original);body.append('image',image,'image.jpg');body.append('thumb',thumb,'thumb.jpg');
 const r=await fetch(config.url+'/functions/v1/luence-media',{method:'POST',headers:{apikey:config.publishableKey,Authorization:'Bearer '+t},body,signal:AbortSignal.timeout(60000)});
 if(!r.ok)throw new ApiError('O servidor não confirmou o envio.',r.status);return r.json();
}
export async function privateMedia(id){const t=await token();if(!t||!configured)throw new ApiError('Sessão necessária.');const r=await fetch(config.url+'/functions/v1/luence-media?asset='+encodeURIComponent(id),{headers:{apikey:config.publishableKey,Authorization:'Bearer '+t}});if(!r.ok)throw new ApiError('Imagem indisponível.');return r.blob()}

export async function mfaEnroll(){const t=await token();if(!t)throw new ApiError('Sessão necessária.');return request('/auth/v1/factors',{method:'POST',token:t,body:{factor_type:'totp',friendly_name:'Luence Space'},write:true})}
export async function mfaRemoveUnverified(id){const t=await token();if(!t)throw new ApiError('Sessão necessária.');return request('/auth/v1/factors/'+encodeURIComponent(id),{method:'DELETE',token:t,write:true})}

export async function releaseStatus(){return rpc('ls_operational_status')}
export async function scheduleControl(ready){return rpc('ls_schedule_control',{p_ready:ready},true)}
export async function adminOps(action,payload={}){return rpc('ls_admin_ops',{p_action:action,p_payload:payload},action!=='list'&&action!=='renewal_draft')}
export async function reports(from,to){const args={p_from:from,p_to:to};const base=await rpc('ls_admin_financial_summary',args);return config.snapshotReportsEnabled?{...base,...await rpc('ls_admin_snapshot_reports',args)}:base}
export async function customerOptions(action,payload={}){return rpc('ls_customer_options',{p_action:action,p_payload:payload},action!=='read')}

export async function adminSetup(payload=null){return rpc('ls_admin_setup',{p_payload:payload},payload!==null)}
export async function publicBusiness(){return rpc('ls_public_business')}

export async function intake(action='read',payload={}){return rpc('ls_intake',{p_action:action,p_payload:payload},action!=='read')}
export async function intakeAdmin(action='read',payload={}){return rpc('ls_intake_admin',{p_action:action,p_payload:payload},action!=='read')}
export async function bookingClients(){return rpc('ls_booking_clients')}

export async function calendarMonth(service,month,ids=[],booking=null){return extrasOperational&&(ids.length||booking)?rpc('ls_extra_month',{p_service:service,p_month:month,p_extra_ids:ids,p_booking:booking}):rpc('ls_calendar_month',{p_service:service,p_month:month})}

export async function resendSignup(email){if(!signupOperational)throw new ApiError('Cadastro aguardando validação do e-mail.');await request('/auth/v1/resend',{method:'POST',body:{email:normalizeEmail(email),type:'signup'},write:true})}

// Phase 04 admin contracts. Every RPC enforces authenticated allowlist + AAL2 on the server.
export const adminCalendar=(from,to,service)=>rpc('ls_admin_calendar',{p_from:from,p_to:to,p_service:service});
export const adminSlots=(day,service,booking=null,ids=[])=>extrasOperational&&ids.length?rpc('ls_extra_slots',{p_day:day,p_service:service,p_booking:booking,p_extra_ids:ids,p_admin:true}):rpc('ls_admin_slots',{p_day:day,p_service:service,p_booking:booking});
export const adminBookingDetail=id=>rpc('ls_admin_booking_detail',{p_id:id});
export const adminServices=()=>rpc('ls_admin_services');
export const adminCustomers=(search='',page=0,size=25,filter='all',from=null,to=null)=>rpc('ls_admin_customers_filtered',{p_search:search,p_page:page,p_size:size,p_filter:filter,p_from:from||null,p_to:to||null});
export const adminCustomerNote=(id,note)=>rpc('ls_admin_customer_note',{p_customer:id,p_note:note},true);
export const adminCustomerDetail=id=>rpc('ls_admin_customer_detail',{p_id:id});
export const adminOverview=()=>rpc('ls_admin_overview');
export const adminCore=(action,payload)=>rpc('ls_admin_core',{p_action:action,p_payload:payload},true);

export const adminRules=()=>rpc('ls_admin_rules');
export const adminRuleAction=(action,payload)=>rpc('ls_admin_rule_action',{p_action:action,p_payload:payload},true);
export const accountTerms=()=>rpc('ls_account_terms');
export const acceptAccountTerms=version=>rpc('ls_account_terms_accept',{p_version:version},true);
export const publishAccountTerms=(terms,privacy,confirmed)=>rpc('ls_admin_account_terms',{p_terms:terms,p_privacy:privacy,p_confirmed:confirmed},true);
export const adminOutbox=()=>rpc('ls_admin_outbox');

export const adminOutboxConfig=lead=>rpc('ls_admin_outbox_config',{p_lead_minutes:lead},true);
