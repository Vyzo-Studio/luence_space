import {readFileSync,existsSync,readdirSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
import assert from 'node:assert/strict';
const sourceFiles=readdirSync('src',{recursive:true}).filter(x=>/\.(mjs|js)$/.test(x)).map(x=>'src/'+x);
for(const p of sourceFiles){execFileSync(process.execPath,['--check',p],{stdio:'inherit'});console.log('SYNTAX PASS '+p)}
for(const [html,script] of [['index.html','src/public.mjs'],['admin3.html','src/admin.mjs']]){const s=readFileSync(html,'utf8');assert.ok(s.includes(script));assert.ok(existsSync(script));assert.match(s,/lang="pt-BR"/);assert.match(s,/name="viewport"/)}
assert.match(readFileSync('membership.html','utf8'),/index\.html#conta/);
const api=readFileSync('src/api.mjs','utf8'),sql=['rebuild.sql','operations.sql','monthly-retirement.sql','intake.sql','booking-refinement.sql','legacy-policy-hardening.sql'].map(p=>readFileSync('supabase/candidates/'+p,'utf8')).join('\n');
for(const match of api.matchAll(/rpc\('(ls_[a-z_]+)'/g))assert.ok(sql.includes('function public.'+match[1]+'('),match[1]+' missing');
const config=readFileSync('src/config.mjs','utf8');
assert.match(config,/signupEnabled:false/);assert.match(config,/recoveryEnabled:false/);
assert.match(sql,/require_admin\(\)/);assert.match(sql,/require_feature\('booking'\)/);
assert.doesNotMatch(api,/service_role/);
console.log('STATIC CONTRACT PASS');
