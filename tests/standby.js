// Synthetic Android checkin data only. No device access.
import {strict as assert} from 'node:assert';
import {standby} from '../tools/standby.js';

const tags = [
    '9,hsp,1,0,"53 DPMAIF_AP"',
    '9,hsp,2,10001,"job/XmppLifecycleWorker"',
    '9,hsp,3,0,"CONNECTED"',
    '9,hsp,4,0,"373 mt6397-rtc"',
    '9,hsp,5,0,"Abort: pending DPMAIF_AP"',
    '9,hsp,6,10002,"rs4-appcode"'
];
const initial = '0,Bl=50,Bs=d,Bp=n,Bt=360,+r,+S,+W,Ecn=3,Pcn=lte,Pss=4';
async function samples(...events) {
    const rows = ['0:RESET:TIME:1700000000000', initial, ...events];
    const result = [];
    for await (const s of standby([...tags, ...rows.map(x => '9,h,' + x)])) result.push(s);
    return result;
}

// Exactly one hour. The Wi-Fi switch stays on even while data is cellular.
const [s] = await samples(
    '0,-S,di=full', '10000,-r', '590000,+r,wr=1',
    '1000,+Ejb=2', '60000,+Elw=2', '30000,-Ejb=2,-r',
    '1109000,+r,wr=4,Ecn=1:"CONNECTED",di=off',
    '1000,wr=5,+w=6', '4000,-r',
    '1195000,+r,wr=0:"54 CCIF_AP_DATA0"', '1000,-r',
    '594000,+r', '1000,wr=1', '4000,Bl=48,+S'
);
assert.deepEqual([s.ms,s.awake,s.doze,s.message], [3600000,112000,1800000,90000]);
assert.deepEqual([s.level,s.endLevel,s.temp], [50,48,36]);
assert.deepEqual([s.cell,s.wifi,s.wifiOn,s.lte,s.signal4], [1800000,1800000,3600000,3600000,3600000]);
assert.deepEqual([s.reasons,s.modem,s.rtc,s.rtcAwake,s.aborts], [4,3,1,5000,1]);
assert.deepEqual([s.messageLocks,s.longLocks,s.rs4,s.unresolved], [1,1,1,0]);
assert.deepEqual(s.withJob, [91000]);
assert.deepEqual(s.withoutJob, [1000]); // Late wr=1 is counted, not paired with +r.

// An inline tag may contain commas. Count only the awake intersection; clip
// the final episode at screen-on even if the job itself continues.
const job = 'u0a1:"job/XmppLifecycleWorker,extra,+S,+BP"';
const [clipped] = await samples(`0,+Ejb=${job}`, '10,-S', '1000,-r',
    '3500000,+r,wr=1', '2000,+S', `10,-Ejb=${job}`);
assert.equal(clipped.message, 3000);
assert.deepEqual(clipped.withJob, [2000]);

// Reject partial intervals, including a brief plug in the middle and a
// reboot that happens to come back at the same charge level.
for (const gap of [
    ['100,+BP', '100,-BP'], ['100,Bp=u', '100,Bp=n'], ['100,Bs=c', '100,Bs=d'],
    ['100:SHUTDOWN', '0:START', '0:TIME:1700000001000', initial],
    ['100:RESET:TIME:1700000000100', initial], ['100:OVERFLOW'], ['-1'],
    ['100:TIME:1700000060000'], ['100:TIME:bad']
]) {
    assert.deepEqual(await samples('0,-S', ...gap, '3600000,+S'), [], gap.join(' '));
}
assert.deepEqual(await samples('3600000,+S', '0,-S', '3600000,-r'), []);
const [next] = await samples('0,-S', '1:TIME:1700000060000', '1,+S',
    '100,-S', '1000:TIME:1700000061102', '1000,+S');
assert.equal(next.ms, 2000); // Wall clock corrections do not change elapsed time.
console.log('Riwayat siaga: batas sesi, jaringan, Doze, pemicu dan durasi terjaga lulus');
