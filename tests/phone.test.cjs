const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
for (const filename of ['script.js', 'admin.js']) {
  const src = fs.readFileSync(filename, 'utf8');
  const digits = src.slice(src.indexOf('function digitsOnly('), src.indexOf('function formatPhoneInput('));
  const start = src.indexOf('function formatPhoneInput(');
  const end = src.indexOf('\nfunction ', start + 1);
  const format = vm.runInNewContext(digits + src.slice(start, end) + '\nformatPhoneInput');
  test(filename + ': telefone nacional e internacional', () => {
    assert.equal(format('61912345678'), '(61) 91234-5678');
    assert.equal(format('+55 61 91234-5678'), '(61) 91234-5678');
    assert.equal(format('55123456789'), '(55) 12345-6789');
    assert.equal(format('6133334444'), '(61) 3333-4444');
  });
}
