(()=>{'use strict';
const rules=[['Mínimo de 8 caracteres',s=>s.length>=8],['Uma letra maiúscula',s=>/[A-Z]/.test(s)],['Uma letra minúscula',s=>/[a-z]/.test(s)],['Um número',s=>/[0-9]/.test(s)],['Um símbolo',s=>/[!@#$%^&*()_+\-=[\]{};':"\\|,.<>/?`~]/.test(s)]];
function valid(s){return rules.every(([,check])=>check(s))}
function attach(input,list,confirm){const update=()=>{list.replaceChildren(...rules.map(([label,check])=>{const li=document.createElement('li');const pass=check(input.value);li.dataset.valid=String(pass);li.textContent=(pass?'✓ ':'○ ')+label;return li}));if(confirm){const li=document.createElement('li');const pass=!!input.value&&input.value===confirm.value;li.dataset.valid=String(pass);li.textContent=(pass?'✓ ':'○ ')+'Senhas iguais';list.append(li)}};input.addEventListener('input',update);confirm?.addEventListener('input',update);update()}
window.LuencePassword=Object.freeze({valid,attach});
})();