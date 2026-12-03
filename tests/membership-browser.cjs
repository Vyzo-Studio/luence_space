const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const widths=[320,360,375,390,414,430,768,1024,1366,1440,1920];
const mock=String.raw`
window.supabase={createClient:()=>{
const day=new Intl.DateTimeFormat('en-CA',{timeZone:'America/Sao_Paulo',year:'numeric',month:'2-digit',day:'2-digit'}).format(new Date());
const end=new Date(day+'T12:00:00Z');end.setUTCDate(end.getUTCDate()+30);
const service={id:'gel-test',name:'Esmaltação teste',price_cents:5000,duration_minutes:90};
const plan={id:'plan-test',name:'Plano de teste',description:'Somente fixture',price_cents:16000,validity_days:30,active:true,published:true,services:[{service_id:service.id,name:service.name,quantity:4}]};
const contract={id:'contract-test',plan_id:plan.id,plan_name:plan.name,customer_name:'Cliente QA',status:'active',price_cents:16000,paid_cents:16000,start_date:day,end_date:end.toISOString().slice(0,10),services:[{service_id:service.id,name:service.name,quantity:4,available:3,used:0,reserved:1}]};
const profile={id:'profile-test',name:'Cliente QA',phone:'61999999999'};
let session={user:{id:'user-test',email:'qa@example.invalid',user_metadata:{}}};
const book={id:'booking-test',service_id:service.id,service_name:service.name,booking_date:day,booking_time:'14:00:00',duration_minutes:90,status:'pending',expires_at:new Date(Date.now()+300000).toISOString(),contract_id:contract.id,plan_name:plan.name,credit_state:'reserved',service_amount_cents:0};
let bookings=[book];
return {auth:{getSession:async()=>({data:{session}}),onAuthStateChange:()=>({data:{subscription:{unsubscribe(){}}}}),signOut:async()=>{session=null;return {error:null}}},rpc:async(name,args)=>{
const data={
luence_membership_me:{profile,identity_kind:'email',server_date:day,server_now:new Date().toISOString(),history:[{event:'reserve',created_at:new Date().toISOString(),service_name:service.name,plan_name:plan.name,quantity:1}],contracts:[contract],payments:[{received_on:day,method:'pix',amount_cents:16000}]},
luence_membership_public_plans:[plan],
luence_get_services:[service],
luence_membership_my_bookings:bookings,
luence_membership_available:['10:00','14:00'],
luence_membership_book:book,
luence_membership_admin_data:{plans:[plan],customers:[profile],contracts:[contract],requests:[],received_cents:16000},
luence_membership_admin_history:{movements:[],payments:[],status_events:[],booking_events:[]},
luence_membership_admin_report:{received_cents:16000,new_contracts:1,renewals:0,active_now:1,outstanding_cents:0,by_method:[{method:'pix',amount_cents:16000,movements:1}]}
};if(name==='luence_membership_book'){window.__booked=args;return {data:book,error:null}}if(name==='luence_membership_cancel_pending'){bookings=[];return {data:true,error:null}}if(Object.prototype.hasOwnProperty.call(data,name))return {data:data[name],error:null};return {data:null,error:{message:'Unexpected mock RPC '+name}};
}}}};
`;
(async()=>{const browser=await chromium.launch({headless:true});try{for(const width of widths){for(const admin of [false,true]){const page=await browser.newPage({viewport:{width,height:900}});const errors=[];page.on('pageerror',e=>errors.push(String(e)));await page.route('https://cdn.jsdelivr.net/**',route=>route.fulfill({status:200,contentType:'application/javascript',body:mock}));await page.route('https://fonts.googleapis.com/**',route=>route.abort());await page.route('https://fonts.gstatic.com/**',route=>route.abort());await page.goto('http://127.0.0.1:8080/'+(admin?'membership-admin.html':'membership.html'));await page.locator(admin?'#admin-area':'#customer').waitFor({state:'visible'});assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=window.innerWidth+1),'overflow '+width+' '+admin);assert.deepEqual(errors,[]);if(admin){await page.getByRole('button',{name:'Ver detalhes'}).click();await page.locator('#detail').waitFor({state:'visible'});await page.getByRole('button',{name:'Consultar período'}).click();await page.locator('#report-results').getByText('Recebido no período:',{exact:false}).waitFor();}else{await page.locator('#home-credits').getByText('3 disponíveis',{exact:false}).waitFor();await page.locator('[data-portal=history]').click();await page.locator('#customer-history').getByText('Crédito reservado',{exact:false}).waitFor();await page.locator('[data-portal=payments]').click();await page.locator('#payment-summary').getByText('Saldo',{exact:false}).waitFor();await page.locator('[data-portal=profile]').click();await page.locator('#identity-status').getByText('WhatsApp de contato não verificado',{exact:false}).waitFor();await page.locator('[data-portal=appointments]').click();await page.locator('#book-form [name=service]').selectOption('gel-test');await page.locator('#book-form [name=time]').selectOption('10:00');await page.locator('#book-form [name=contract]').selectOption('contract-test');await page.locator('#book-submit').click();await page.waitForFunction(()=>window.__booked?.p_contract_id==='contract-test');await page.locator('#my-bookings .panel').first().waitFor();}assert.deepEqual(errors,[]);await page.locator('#logout').click();await page.locator('#auth').waitFor({state:'visible'});assert.equal(await page.locator(admin?'#admin-contracts':'#contracts').textContent(),'');if(!admin){assert.equal(await page.locator('#customer-history').textContent(),'');assert.equal(await page.locator('#home-credits').textContent(),'');assert.equal(await page.locator('#portal-nav').isVisible(),false);}assert.deepEqual(errors,[]);await page.close();console.log('PASS',width,admin?'admin':'cliente');}}}finally{await browser.close()}})().catch(e=>{console.error(e);process.exitCode=1});
