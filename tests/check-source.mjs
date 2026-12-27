import {readFileSync,existsSync,readdirSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
import assert from 'node:assert/strict';
const sourceFiles=readdirSync('src',{recursive:true}).filter(x=>/\.(mjs|js)$/.test(x)).map(x=>'src/'+x);
for(const p of sourceFiles){execFileSync(process.execPath,['--check',p],{stdio:'inherit'});console.log('SYNTAX PASS '+p)}
for(const [html,script] of [['index.html','src/public.mjs'],['admin3.html','src/admin.mjs']]){const s=readFileSync(html,'utf8');assert.ok(s.includes(script));assert.ok(existsSync(script));assert.match(s,/lang="pt-BR"/);assert.match(s,/name="viewport"/)}
assert.match(readFileSync('membership.html','utf8'),/index\.html#conta/);
const api=readFileSync('src/api.mjs','utf8'),sql=['rebuild.sql','operations.sql','monthly-retirement.sql','intake.sql','booking-refinement.sql','legacy-policy-hardening.sql','phase04-admin-core.sql','phase04-finance.sql','phase04-account-events.sql','phase042-extras.sql','phase042-service-media.sql','phase042-price-adjustment.sql','phase042-outbox-worker.sql','phase042-offline-intake.sql','phase043-offline-link.sql','phase043-service-upload.sql','phase043-booking-refunds.sql','phase043-cms-drafts.sql','phase043-admin-session.sql','phase043-notification-adapter.sql','phase043-reporting.sql'].map(p=>readFileSync('supabase/candidates/'+p,'utf8')).join('\n');
for(const match of api.matchAll(/rpc\('(ls_[a-z_]+)'/g))assert.ok(sql.includes('function public.'+match[1]+'('),match[1]+' missing');
const {config}=await import('../src/config.mjs');
for(const k of ['signupEnabled','recoveryEnabled','adminRecoveryEnabled','extraServicesEnabled','offlineLinkEnabled','accountEnabled','writesEnabled','publicApiReady','adminEnabled'])assert.equal(typeof config[k],'boolean',k+' must be explicit');
assert.match(sql,/require_admin\(\)/);assert.match(sql,/require_feature\('booking'\)/);
assert.doesNotMatch(api,/service_role/);
console.log('STATIC CONTRACT PASS');
