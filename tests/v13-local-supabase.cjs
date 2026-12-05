'use strict';
const assert=require('node:assert/strict');
const {createClient}=require('@supabase/supabase-js');
const {createHmac,randomBytes}=require('node:crypto');
const {execFileSync}=require('node:child_process');
const jpeg=require('jpeg-js');
const api=process.env.API_URL;
const anonKey=process.env.ANON_KEY, serviceKey=process.env.SERVICE_ROLE_KEY;
assert.ok(api&&['127.0.0.1','localhost'].includes(new URL(api).hostname),'Refuse nonlocal target');
assert.ok(anonKey&&serviceKey&&/^[a-f0-9]{12,64}$/.test(process.env.QA_DB_CONTAINER||''),'Missing local credentials/container');
const opts={auth:{persistSession:false,autoRefreshToken:false,detectSessionInUrl:false}};
const service=createClient(api,serviceKey,opts);
const publicClient=createClient(api,anonKey,opts);
const admin=createClient(api,anonKey,opts), client=createClient(api,anonKey,opts);
const ok=(r,what)=>{if(r.error)throw new Error(what+' failed ('+(r.error.code||r.error.status||'unknown')+')');return r.data};
function totp(secret){
 const alpha='ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';let v=0,n=0;const bytes=[];
 for(const c of secret.toUpperCase().replace(/=+$/,'')){const k=alpha.indexOf(c);assert.ok(k>=0);v=(v<<5)|k;n+=5;if(n>=8){bytes.push((v>>>(n-8))&255);n-=8}}
 const counter=Buffer.alloc(8);counter.writeBigUInt64BE(BigInt(Math.floor(Date.now()/30000)));
 const mac=createHmac('sha1',Buffer.from(bytes)).update(counter).digest();const offset=mac[mac.length-1]&15;
 return String((mac.readUInt32BE(offset)&0x7fffffff)%1000000).padStart(6,'0');
}
(async()=>{
 const password='Qa!'+randomBytes(24).toString('hex');
 const adminMail='admin@luence-qa.invalid',clientMail='client@luence-qa.invalid';
 const a=ok(await service.auth.admin.createUser({email:adminMail,password,email_confirm:true}),'synthetic admin creation').user;
 const c=ok(await service.auth.admin.createUser({email:clientMail,password,email_confirm:true}),'synthetic customer creation').user;
 assert.match(a.id,/^[0-9a-f-]{36}$/);assert.notEqual(a.id,c.id);
 execFileSync('docker',['exec','-i',process.env.QA_DB_CONTAINER,'psql','-X','-v','ON_ERROR_STOP=1','-U','postgres','-d','postgres'],{input:"INSERT INTO public.luence_admin_users(user_id) VALUES ('"+a.id+"'); NOTIFY pgrst, 'reload schema';",stdio:['pipe','ignore','pipe']});
 const wrong=await client.auth.signInWithPassword({email:clientMail,password:'Wrong!'+randomBytes(16).toString('hex')});assert.ok(wrong.error);
 const sa=ok(await admin.auth.signInWithPassword({email:adminMail,password}),'actual admin login').session;
 const sc=ok(await client.auth.signInWithPassword({email:clientMail,password}),'actual customer login').session;
 assert.ok(sa.access_token&&sc.access_token);
 assert.equal(ok(await admin.rpc('luence_portfolio_upload_allowed'),'admin RPC'),true);
 assert.equal(ok(await client.rpc('luence_portfolio_upload_allowed'),'customer RPC'),false);
 assert.ok((await publicClient.rpc('luence_portfolio_upload_allowed')).error,'anonymous upload permission');
 assert.ok((await client.rpc('luence_cms6_admin')).error,'customer CMS authorization');
 assert.ok((await publicClient.rpc('luence_color7_public')).error,'retired catalog RPC authorization');
 assert.ok(ok(await publicClient.rpc('luence_get_services'),'public services').length>=2);
 assert.ok(ok(await publicClient.rpc('luence_cms6_public'),'public CMS').works.length===8);
 assert.ok((await publicClient.from('luence_bookings').select('id')).error,'direct anonymous bookings access');
 console.log('PASS actual signed sessions, role checks and public reads');
 const enrollment=ok(await admin.auth.mfa.enroll({factorType:'totp',friendlyName:'Synthetic QA'}),'TOTP enrollment');
 const challenge=ok(await admin.auth.mfa.challenge({factorId:enrollment.id}),'TOTP challenge');
 ok(await admin.auth.mfa.verify({factorId:enrollment.id,challengeId:challenge.id,code:totp(enrollment.totp.secret)}),'TOTP verify');
 const assurance=ok(await admin.auth.mfa.getAuthenticatorAssuranceLevel(),'TOTP assurance');
 assert.equal(assurance.currentLevel,'aal2');
 console.log('PASS actual local TOTP and AAL2 (application enforcement remains separate)');
 const current=ok(await admin.auth.getSession(),'MFA session').session;
 const buffer=jpeg.encode({data:Buffer.from([255,255,255,255,255,255,255,255,255,255,255,255,255,255,255,255]),width:2,height:2},80).data;
 const upload=token=>fetch(api+'/functions/v1/luence-color7-image',{method:'POST',headers:{apikey:anonKey,Authorization:'Bearer '+token,'Content-Type':'image/jpeg',Origin:'https://vyzo-studio.github.io'},body:buffer});
 const denied=await upload(sc.access_token);assert.equal(denied.status,403,'customer upload forbidden');
 const anonymous=await upload(anonKey);assert.ok([401,403].includes(anonymous.status),'anonymous upload forbidden');
 const uploaded=await upload(current.access_token);assert.equal(uploaded.status,200,'admin upload failed');
 const result=await uploaded.json();assert.ok(result.id&&result.width===2&&result.height===2);
 assert.equal(ok(await publicClient.rpc('luence_color7_image',{p_id:result.id}),'unpublished image read'),null);
 console.log('PASS actual Edge upload, forbidden customer/anonymous and unpublished image isolation');
 const refreshed=ok(await client.auth.refreshSession(),'session refresh');assert.ok(refreshed.session.access_token);
 ok(await client.auth.signOut(),'logout');assert.equal(ok(await client.auth.getSession(),'logout check').session,null);
 console.log('PASS refresh and logout; no production users or credentials used');
 async function captureMail(email,seen,type){
  const mailBase='http://127.0.0.1:55324';
  for(let i=0;i<30;i++){
   const list=await fetch(mailBase+'/api/v1/messages',{signal:AbortSignal.timeout(4000)});
   if(!list.ok)throw Error('Local Mailpit list failed');
   const body=await list.json();
   for(const summary of body.messages||[]){
    if(seen.has(summary.ID)||!(summary.To||[]).some(x=>x.Address===email))continue;
    seen.add(summary.ID);
    const res=await fetch(mailBase+'/api/v1/message/'+encodeURIComponent(summary.ID));
    if(!res.ok)throw Error('Local Mailpit message failed');
    const msg=await res.json();
    const matches=[...String(msg.HTML||'').matchAll(/href=["']([^"']+)["']/gi)].map(m=>m[1].replace(/&amp;/g,'&'));
    const link=matches.find(x=>{try{const u=new URL(x);return ['localhost','127.0.0.1'].includes(u.hostname)&&u.pathname==='/auth/v1/verify'&&u.searchParams.get('type')===type}catch{return false}});
    if(!link)throw Error('Expected local '+type+' verification link not present');
    const verification=await fetch(link,{redirect:'manual',signal:AbortSignal.timeout(10000)});
    assert.ok([301,302,303,307,308].includes(verification.status),'Local email verification did not redirect');
    const target=new URL(verification.headers.get('location'));
    assert.ok(['localhost','127.0.0.1'].includes(target.hostname),'Refuse nonlocal auth redirect');
    const params=new URLSearchParams(target.hash.slice(1));assert.ok(!params.get('error'),'Verification redirect error');
    return params;
   }
   await new Promise(resolve=>setTimeout(resolve,500));
  }
  throw Error('Local test email not received: '+type);
 }
 const email='signup-recovery@luence-qa.invalid',signupClient=createClient(api,anonKey,opts),seen=new Set();
 const first=ok(await signupClient.auth.signUp({email,password,options:{emailRedirectTo:'http://127.0.0.1:3000'}}),'synthetic signup');
 assert.equal(first.session,null,'Signup must await confirmation');
 await captureMail(email,seen,'signup');
 const account=ok(await signupClient.auth.signInWithPassword({email,password}),'login after email confirmation');
 const originalUid=account.user.id;
 const profileId=ok(await signupClient.rpc('luence_membership_register_profile',{p_name:'Synthetic recovery QA',p_phone:'61999990012'}),'synthetic profile');
 assert.match(originalUid,/^[0-9a-f-]{36}$/);assert.match(profileId,/^[0-9a-f-]{36}$/);
 const fixture="DO $qa$ DECLARE pid uuid; mid uuid; dd date; tm time; svc text:='qa-service-a'; BEGIN "+
 "PERFORM set_config('request.jwt.claim.sub','"+a.id+"',true); "+
 "pid:=public.luence_membership_admin_save_plan(null,'Synthetic recovery plan','',10000,30,jsonb_build_array(jsonb_build_object('service_id',svc,'quantity',2)),false,true); "+
 "mid:=public.luence_membership_admin_assign(gen_random_uuid(),'"+profileId+"'::uuid,pid,timezone('America/Sao_Paulo',now())::date); "+
 "PERFORM public.luence_membership_admin_pay(gen_random_uuid(),mid,10000,'pix',timezone('America/Sao_Paulo',now())::date); "+
 "SELECT d::date,time '08:00' INTO dd,tm FROM generate_series(timezone('America/Sao_Paulo',now())::date+1,timezone('America/Sao_Paulo',now())::date+7,interval '1 day') d WHERE public.luence_is_open_day(d::date) LIMIT 1; "+
 "PERFORM set_config('request.jwt.claim.sub','"+originalUid+"',true); PERFORM public.luence_membership_book(gen_random_uuid(),mid,svc,dd,tm); END;$qa$;";
 execFileSync('docker',['exec','-i',process.env.QA_DB_CONTAINER,'psql','-X','-v','ON_ERROR_STOP=1','-U','postgres','-d','postgres'],{input:fixture,stdio:['pipe','ignore','pipe']});
 const before=ok(await signupClient.rpc('luence_membership_me'),'profile snapshot before reset');
 const bookingsBefore=ok(await signupClient.rpc('luence_membership_my_bookings'),'bookings snapshot before reset');
 assert.equal(before.profile.id,profileId);assert.ok(before.contracts.length&&before.payments.length&&before.history.length&&bookingsBefore.length);

 ok(await signupClient.auth.signOut(),'signup logout');
 ok(await signupClient.auth.resetPasswordForEmail(email,{redirectTo:'http://127.0.0.1:3000'}),'local password recovery request');
 async function codeMail(recipient,seen){
  for(let i=0;i<30;i++){
   const list=await fetch('http://127.0.0.1:55324/api/v1/messages');assert.ok(list.ok);
   for(const summary of (await list.json()).messages||[]){
    if(seen.has(summary.ID)||!(summary.To||[]).some(x=>x.Address===recipient))continue;
    seen.add(summary.ID);
    const res=await fetch('http://127.0.0.1:55324/api/v1/message/'+encodeURIComponent(summary.ID));assert.ok(res.ok);
    const msg=await res.json(),html=String(msg.HTML||'');
    assert.ok(html.includes('LUENCE SPACE')&&html.includes('10 minutos')&&!html.includes('/auth/v1/verify'));
    const match=html.match(/>\s*(\d{6})\s*</);assert.ok(match,'numeric code missing');return match[1];
   }
   await new Promise(resolve=>setTimeout(resolve,500));
  }throw Error('Local numeric email not received');
 }
 const otp=await codeMail(email,seen);
 // An immediate resend is subject to the provider's per-user minimum interval.
 const repeated=await signupClient.auth.resetPasswordForEmail(email);
 if(repeated.error)assert.ok(repeated.error.status===429||repeated.error.code==='over_email_send_rate_limit');
 await new Promise(resolve=>setTimeout(resolve,500));
 const mailList=await fetch('http://127.0.0.1:55324/api/v1/messages');assert.ok(mailList.ok);
 assert.ok(!(await mailList.json()).messages.some(m=>!seen.has(m.ID)&&(m.To||[]).some(x=>x.Address===email)),'Provider delivered duplicate recovery inside cooldown');
 const unknown=await signupClient.auth.resetPasswordForEmail('unregistered-'+randomBytes(4).toString('hex')+'@luence-qa.invalid');
 assert.ok(!unknown.error||unknown.error.status===429,'Unexpected unknown-account recovery response');
 console.log('PASS provider recovery cooldown blocks duplicate mail; neutral unknown-account response');
 console.log('PASS A01 numeric branded recovery email captured by actual local Mailpit');
 const other='other-otp@luence-qa.invalid';
 ok(await service.auth.admin.createUser({email:other,password,email_confirm:true}),'other synthetic account');
 assert.ok((await signupClient.auth.verifyOtp({email:other,token:otp,type:'recovery'})).error,'Mismatched email accepted');
 const invalid=otp==='000000'?'000001':'000000';
 assert.ok((await signupClient.auth.verifyOtp({email,token:invalid,type:'recovery'})).error,'Invalid OTP accepted');
 const verification=ok(await signupClient.auth.verifyOtp({email,token:otp,type:'recovery'}),'numeric recovery OTP');
 assert.ok(verification.session);const uid=verification.user.id;
 const replay=createClient(api,anonKey,opts);
 assert.ok((await replay.auth.verifyOtp({email,token:otp,type:'recovery'})).error,'Reused OTP accepted');
 // Direct Auth requests must reject each weak password, not just the browser.
 const weak=['Ab1!abc','abcdefgh1!','ABCDEFGH1!','Abcdefgh!','Abcdefgh1'];
 for(const pw of weak){
  assert.ok((await signupClient.auth.updateUser({password:pw})).error,'Weak reset accepted');
  const trial=createClient(api,anonKey,opts);
  const rr=await trial.auth.signUp({email:'weak-'+randomBytes(5).toString('hex')+'@luence-qa.invalid',password:pw});
  assert.ok(rr.error,'Weak registration accepted');
 }
 console.log('PASS A03 direct Auth rejects all five weak password cases in reset and registration');
 const newPassword='Qa!'+randomBytes(24).toString('hex');
 ok(await signupClient.auth.updateUser({password:newPassword}),'password update');
 ok(await signupClient.auth.signOut({scope:'global'}),'recovery logout');
 assert.ok((await signupClient.auth.signInWithPassword({email,password})).error,'Old password accepted after reset');
 const login=ok(await signupClient.auth.signInWithPassword({email,password:newPassword}),'new password login');
 assert.equal(login.user.id,uid);assert.equal(uid,originalUid);
 const after=ok(await signupClient.rpc('luence_membership_me'),'profile after reset');
 const bookingsAfter=ok(await signupClient.rpc('luence_membership_my_bookings'),'bookings after reset');
 assert.deepEqual(after.profile,before.profile);assert.deepEqual(after.contracts,before.contracts);assert.deepEqual(after.payments,before.payments);assert.deepEqual(after.history,before.history);
 assert.deepEqual(bookingsAfter.map(x=>x.id),bookingsBefore.map(x=>x.id));
 console.log('PASS A04 actual linked customer profile, contracts, payments, history and booking IDs survive password recovery');
 ok(await signupClient.auth.signOut(),'final logout');
 console.log('PASS A04 same user ID, new password accepted and old password rejected');
 // Expiry test: backdate only synthetic recovery timestamp in isolated database.
 ok(await replay.auth.resetPasswordForEmail(other),'second synthetic recovery request');
 const expired=await codeMail(other,seen);
 execFileSync('docker',['exec','-i',process.env.QA_DB_CONTAINER,'psql','-X','-v','ON_ERROR_STOP=1','-U','postgres','-d','postgres'],{input:"UPDATE auth.users SET recovery_sent_at=now()-interval '11 minutes' WHERE email='"+other+"';",stdio:['pipe','ignore','pipe']});
 assert.ok((await replay.auth.verifyOtp({email:other,token:expired,type:'recovery'})).error,'Expired OTP accepted');
 console.log('PASS A02 invalid, mismatched, replayed and expired OTP rejected in local Auth');

})().catch(e=>{console.error('Local integration assertion failed: '+e.message.replace(/eyJ[A-Za-z0-9_.-]+|sb_(?:secret|publishable)_[A-Za-z0-9_-]+/g,'[redacted]'));process.exitCode=1});
