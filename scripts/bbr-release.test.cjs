'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { planCleanup } = require('./cleanup-releases.cjs');
const release = (id, variant, complete = true) => ({
  id, tag_name: `xanmod-cloud-6.18-v3-amd-${variant ? variant + '-' : ''}${id}`,
  assets: (complete ? ['image', 'headers'] : ['image']).map(kind => ({
    state: 'uploaded', size: 42,
    name: `linux-${kind}-6.18.66-x64v3-cloud-v3-amd-${variant}-xanmod1_6.18.66-1_amd64.deb`,
  })),
});
test('BBRv1 and BBRv3 releases clean up independently and leave legacy packages alone', () => {
  const entries = [release(1, ''), release(2, 'bbrv1'), release(3, 'bbrv3'), release(4, 'bbrv1'), release(5, 'bbrv3')];
  assert.deepEqual(planCleanup(entries).remove.map(r => r.id), [2, 3]);
  assert.deepEqual(planCleanup(entries, { version: '6.18', profile: 'v3-amd', bbr: 'bbrv1' }).remove.map(r => r.id), [2]);
});
test('a newer incomplete or mislabelled release does not delete the last complete release', () => {
  const good = release(2, 'bbrv1');
  const incomplete = release(3, 'bbrv1', false);
  const wrong = { ...release(4, 'bbrv1'), assets: release(4, 'bbrv3').assets };
  assert.deepEqual(planCleanup([good, incomplete, wrong]), { keep: [good], remove: [] });
});
