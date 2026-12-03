const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const src = fs.readFileSync('script.js', 'utf8');
const body = src.slice(src.indexOf('async function loadBookingAvailability()'), src.indexOf('async function loadBookingServices()'));
function context() {
  const calls = [];
  const ctx = vm.createContext({
    bookingDays: {}, bookingTimes: {}, console: { error() {} },
    availabilityVersion: 0, availabilityReady: false, selectedBookingService: { id: 'first' },
    selectedBookingDate: '', selectedBookingTime: '', unavailableSlots: new Set(),
    getBusinessNowParts: () => ({ date: '2026-12-03' }), addDaysToKey: () => '2027-01-02',
    updateBookingSubmitState() {}, renderBookingDays() {}, renderBookingTimes() {}, updateBookingSummary() {},
    showBookingMessage() {}, hasAvailableSlot: () => true, isSlotUnavailable: () => false,
    luenceRpc: () => new Promise((resolve,reject) => calls.push({resolve,reject}))
  });
  vm.runInContext(body, ctx);
  return {ctx,calls};
}
test('resposta antiga não substitui seleção recente', async () => {
  const {ctx,calls} = context();
  const first = ctx.loadBookingAvailability();
  ctx.selectedBookingService = { id: 'second' };
  const second = ctx.loadBookingAvailability();
  calls[1].resolve([{booking_date:'2026-12-05',booking_time:'09:00:00'}]);
  await second;
  calls[0].resolve([{booking_date:'2026-12-05',booking_time:'08:00:00'}]);
  await first;
  assert.equal(ctx.availabilityReady,true);
  assert.deepEqual([...ctx.unavailableSlots],['2026-12-05|09:00']);
});
test('erro de rede invalida seleção anterior', async () => {
  const {ctx,calls} = context();
  ctx.availabilityReady = true;
  ctx.selectedBookingTime = '09:00';
  const loading = ctx.loadBookingAvailability();
  assert.equal(ctx.availabilityReady,false);
  calls[0].reject(new Error('offline'));
  await loading;
  assert.equal(ctx.availabilityReady,false);
  assert.equal(ctx.selectedBookingTime,'');
});
