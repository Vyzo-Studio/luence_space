import test from 'node:test';
import assert from 'node:assert/strict';
import {timelineData,timelineTime} from '../src/admin-timeline.mjs';
test('shared clock contains early/late exceptions and retains real starts without synthesizing slots',()=>{
 const d=timelineData([
 {day:'2026-12-22',state:'available',windows:[{start_time:'07:00',end_time:'19:30'}],breaks:[{start_time:'12:00',end_time:'13:00'}],exceptions:[],bookings:[{service_name:'F1',status:'confirmed',start_time:'08:00',end_time:'10:30'},{status:'cancelled',start_time:'11:00',end_time:'12:00'}],slots:['10:30','13:00']},
 {day:'2026-12-23',state:'closed',windows:[],breaks:[{start_time:'00:00',end_time:'24:00'}],bookings:[],slots:[]}
 ],{start_time:'08:00',end_time:'18:30'});
 assert.deepEqual([d.start,d.end],[420,1200]);
 assert.equal(d.rows[0].occupied.length,1);
 assert.deepEqual(d.rows[0].slots,[630,780]);
 assert.equal(d.rows[1].closed,true);
 assert.deepEqual(d.rows[1].pauses,[]);
 assert.equal(timelineTime(1440),'24:00');
});
