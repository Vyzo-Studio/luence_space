import {readFileSync,existsSync,readdirSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
import assert from 'node:assert/strict';
const sourceFiles=readdirSync('src',{recursive:true}).filter(x=>/\.(mjs|js)$/.test(x)).map(x=>'src/'+x);
for(const p of sourceFiles){execFileSync(process.execPath,['--check',p],{stdio:'inherit'});console.log('SYNTAX PASS '+p)}
for(const [html,script] of [['index.html','src/public.mjs'],['admin3.html','src/admin.mjs']]){const s=readFileSync(html,'utf8');assert.ok(s.includes(script));assert.ok(existsSync(script));assert.match(s,/lang="pt-BR"/);assert.match(s,/name="viewport"/)}
assert.match(readFileSync('membership.html','utf8'),/index\.html#conta/);
const api=readFileSync('src/api.mjs','utf8'),sql=readFileSync('supabase/candidates/rebuild.sql','utf8');
for(const match of api.matchAll(/rpc\('(ls_[a-z_]+)'/g))assert.ok(sql.includes('function public.'+match[1]+'('),match[1]+' missing');
assert.match(readFileSync('src/config.mjs','utf8'),/writesEnabled:false/);
assert.doesNotMatch(api,/service_role/);
console.log('STATIC CONTRACT PASS');
