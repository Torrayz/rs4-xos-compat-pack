import { strict as assert } from 'node:assert';

export async function checkRenderer({ data, el, text, pick, press, chosen, calls, fail }) {
  const original = data.games, start = calls.length;
  const groups = () => el('drivers').querySelectorAll('.seg');
  const writes = () => calls.slice(start).filter(line => !line.startsWith('page '));
  assert(!el('drivers').disabled);
  assert.equal(groups().length, 2);
  assert.equal(chosen(groups()[0]), 'default');
  assert.equal(chosen(groups()[1]), 'native');
  assert(!text('drivers').includes('Racer'));
  assert.match(text('drivers'), /Mobile LegendsJejak GPU Android: OpenGL ES/);
  await pick(groups()[0], 'angle');
  assert.match(text('askText'), /Mobile Legends: Bawaan → ANGLE.*Vulkan/);
  await press('askNo');
  assert.equal(chosen(groups()[0]), 'default');
  await pick(groups()[0], 'angle');
  await press('refresh');
  await press('askYes');
  assert.deepEqual(writes(), []);
  await pick(groups()[0], 'angle');
  await press('askYes');
  assert.deepEqual(writes(), ['renderer com.mobile.legends angle default']);
  assert.equal(chosen(groups()[0]), 'angle');
  assert.equal(chosen(groups()[1]), 'native');
  assert.match(text('drivers'), /Jejak GPU Android: OpenGL ES/);
  assert.equal(chosen(el('games').querySelector('.seg')), '80');
  fail(true);
  await pick(groups()[0], 'native');
  await press('askYes');
  fail(false);
  assert.equal(chosen(groups()[0]), 'angle');
  assert.match(text('toast'), /Gagal simpan/);
  await pick(groups()[0], 'default');
  await press('askYes');
  assert.equal(data.games, original);
  assert.equal(chosen(groups()[0]), 'default');
  assert.deepEqual(writes().slice(1), ['renderer com.mobile.legends native angle', 'renderer com.mobile.legends default angle']);
  data.games = original.replace('native unknown', 'native vulkan');
  await press('refresh');
  assert.match(text('drivers'), /Jejak GPU Android: Vulkan.*Vulkan asli diatur oleh game/);
  data.games = original.replace('default gles', 'native angle');
  await pick(groups()[0], 'angle');
  await press('askYes');
  assert.match(text('toast'), /Pilihan Android berubah/);
  assert.equal(chosen(groups()[0]), 'native');
  assert.match(text('drivers'), /Jejak GPU Android: ANGLE/);
  for (const state of ['native', 'busy', 'global', 'features', 'invalid', 'unknown']) {
    data.games = original.replace('Driver RS4: ok', `Driver RS4: ${state}`);
    await press('refresh');
    assert(text('driverHint').length > 10);
    if (state === 'invalid' || state === 'unknown') assert.equal(groups().length, 0);
    else for (const button of groups()[0].children)
      assert.equal(button.disabled, state !== 'native' || button.dataset.value === 'angle');
  }
  data.games = original;
  await press('refresh');
}
