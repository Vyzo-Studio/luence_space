'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const {execFileSync}=require('node:child_process');
const rules=[/\bsb_secret_[A-Za-z0-9_-]{12,}/g,/\bgh[pousr]_[A-Za-z0-9]{30,}/g,/\bgithub_pat_[A-Za-z0-9_]{30,}/g,/-----BEGIN (?:RSA |EC |OPENSSH |DSA )?PRIVATE KEY-----/g];
function privileged(text){
  if(rules.some(r=>{r.lastIndex=0;return r.test(text)}))return true;
  for(const m of text.matchAll(/\beyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+/g)){
    try{const p=JSON.parse(Buffer.from(m[0].split('.')[1],'base64url'));if(p.role==='service_role'||p.role==='supabase_admin')return true;}catch{}
  }
  return false;
}
test('scanner distinguishes publishable and privileged synthetic values',()=>{
  assert.equal(privileged('sb_publishable_'+'x'.repeat(32)),false);
  assert.equal(privileged('sb_secret_'+'x'.repeat(32)),true);
  const jwt=role=>'eyJhbGciOiJIUzI1NiJ9.'+Buffer.from(JSON.stringify({role})).toString('base64url')+'.synthetic';
  assert.equal(privileged(jwt('anon')),false);
  assert.equal(privileged(jwt('service_role')),true);
});
test('tracked text has no matched privileged credential patterns or private env files',()=>{
  const files=execFileSync('git',['ls-files','-z']).toString().split('\0').filter(Boolean);
  let matches=0;
  for(const p of files){
    if(p===__filename.split('/').slice(-2).join('/')||p==='tests/security-v13.test.cjs')continue;
    if(/(^|\/)\.env(?:\.|$)/.test(p)&&!/\.(example|template|sample)$/.test(p))matches++;
    if(!/\.(?:html?|[cm]?js|tsx?|json|sql|md|ya?ml|txt|env|toml|ini|xml|map|css|sh)$/i.test(p))continue;
    if(privileged(fs.readFileSync(p,'utf8')))matches++;
  }
  assert.equal(matches,0,'Credential-pattern or environment-file matches detected; investigate privately (no values or locations printed).');
});
test('active pages do not link to the retired color catalog or load HTTP scripts',()=>{
  for(const p of ['index.html','admin.html','admin3.html','membership.html','membership-admin.html']){
    const html=fs.readFileSync(p,'utf8');
    assert.equal(/href\s*=\s*["'](?:\.\/)?cores\.html(?:[?#][^"']*)?["']/i.test(html),false,p);
    assert.equal(/<script\b[^>]*\bsrc\s*=\s*["']http:\/\//i.test(html),false,p);
  }
  const retired=fs.readFileSync('cores.html','utf8');
  assert.match(retired,/descontinuada/i);
  assert.doesNotMatch(retired,/<script\b/i);
});

test('dedicated Luence project configuration and cache revision',()=>{const config=fs.readFileSync('config.js','utf8');assert.match(config,/https:\/\/ftczbzgpezammxnjtyri\.supabase\.co/);assert.match(config,/publishableKey:\s*"sb_publishable_/);assert.doesNotMatch(config,/pmhpgrdeknzbvegkrnxi/);for(const p of ['index.html','admin.html','admin3.html','membership.html','membership-admin.html'])assert.match(fs.readFileSync(p,'utf8'),/config\.js\?v=13\.1-luence/);});

test('active runtime excludes catalog-specific links and RPCs',()=>{for(const p of ['index.html','admin.html','admin3.html','membership.html','membership-admin.html','script.js','admin3.js','membership.js','cms6-admin.js']){const c=fs.readFileSync(p,'utf8');assert.doesNotMatch(c,/cores\.html|color7-(?:public|admin)\.js|luence_color7_(?:public|admin|save|publish)|luence_color9_[a-z_]+/,p)}assert.match(fs.readFileSync('cores.html','utf8'),/descontinuada/)});
