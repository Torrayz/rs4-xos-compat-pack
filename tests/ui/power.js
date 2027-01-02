import { strict as assert } from 'node:assert';

// One uninterrupted 12-minute game, with perfect frames and a rising board
// temperature. Change only the D/V power readings between runs.
const record = (shareAndCurrent, powerCounts) => [
  'M|1798050100|com.mobile.legends|Performa|12|120|120|0|46|40|0|0|0|0|0|120|0|70|10|700|0',
  'P|' + [43, 43, 44, 44, 44, 45, 45, 45, 46].map(t => `120,120,${t}`).join(' '),
  'G|1|144|144|0|120|0|0', 'H|30|720|', 'F|1|690|82800|0|0',
  `D|100|wifi|80|75|${shareAndCurrent}|open|on|38|90|300|custom`,
  `V|1|0|auto|game|wifi|144|${powerCounts}|0`, 'T|720|0|0|0|0|120',
].join('\n');

export const battery = record('0|400', '0|144|0|0');
export const mixed = record('50|700', '72|72|30|0');
export const briefCharge = record('0|400', '1|143|0|0');
export const changedPause = record('100|0', '144|0|20|0');

export function checkPower(smart) {
  const parse = text => smart.parseHistory(text)[0];
  const score = text => smart.matchScore(parse(text));
  assert.equal(score(battery).score, 100);
  assert(smart.thermalForecast(parse(battery)).available);
  // A partial battery current, however large, is never charged to the whole game.
  for (const text of [mixed, briefCharge, changedPause, record('100|0', '144|0|144|0'),
    record('50|2200', '72|72|0|0'), record('50|0', '72|0|72|0'), mixed.replace('V|1|0', 'V|1|1')]) {
    const result = score(text);
    assert.equal(result.score, 90);
    assert.equal(result.weight, 90);
    assert.equal(result.missing.length, 0);
    assert(!result.basis.join().includes('Arus baterai'));
  }
  for (const text of [mixed, briefCharge, changedPause]) assert(!smart.thermalForecast(parse(text)).available);
  // Missing, conflicting and unreadable data are not evidence of a power change.
  for (const text of [record('49|700', '72|72|30|0'), record('50|700', '72|72|30|1'),
    record('50|700', '72|73|0|0'), record('50|700', '72|72|73|0'), record('50|700', '72|0|0|0'),
    record('0|400', '0|100|0|0'), mixed.replace(/^V\|.*$/m, ''), mixed.replace(/^D\|.*$/m, ''),
    mixed + '\nV|1|0|auto|game|wifi|144|72|72|0|0|0', mixed.replace('F|1|690', 'F|1|240'),
    mixed.replace('T|720|0', 'T|720|721'), mixed.replace('Performa|12', 'Performa|2')]) {
    assert.equal(score(text).score, null, text);
  }
}
