'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const path = require('node:path');
const { buildMatrix } = require('./build-matrix.cjs');
const versions = ['6.12', '6.18', '7.0', '7.3'];
const profiles = ['v2-intel', 'v2-amd', 'v3-intel', 'v3-amd'];
const sha = 'a'.repeat(40);

function discover(event) {
  // Simulate a missing 7.0 branch during scheduled runs without contacting GitLab.
  return JSON.parse(execFileSync('bash', ['-c', `
    git() { [[ "$GITHUB_EVENT_NAME" != schedule || "$*" != *refs/heads/7.0 ]]; }
    source scripts/discover-versions.sh
  `], { cwd: path.resolve(__dirname, '..'), env: { ...process.env, GITHUB_EVENT_NAME: event } }));
}

test('scheduled builds skip 7.0 before branch checks and produce 20 jobs', () => {
  const scheduled = discover('schedule');
  assert.deepEqual(scheduled, ['6.12', '6.18', '7.3']);
  const entries = buildMatrix(scheduled, profiles, 'both', () => sha);
  assert.equal(entries.length, 20);
  assert.equal(entries.filter(e => e.bbr === 'bbrv1').length, 8);
});

test('manual defaults build 24 jobs and resolve each series once', () => {
  assert.deepEqual(discover('workflow_dispatch'), versions);
  const calls = [];
  const entries = buildMatrix(versions, profiles, 'both', version => { calls.push(version); return sha; });
  assert.deepEqual(calls, versions);
  assert.equal(entries.length, 24);
  assert.equal(entries.filter(e => e.bbr === 'bbrv1').length, 8);
  assert(entries.every(e => e.source_sha === sha));
});

test('explicit BBRv1 never builds BBRv3 on unsupported series', () => {
  for (const variant of ['both', 'bbrv3']) {
    const rows = buildMatrix([...versions, '7.2'], [profiles[0]], variant, () => sha);
    for (const version of ['6.12', '7.0', '7.2']) {
      assert.deepEqual(rows.filter(e => e.version === version).map(e => e.bbr), ['bbrv3']);
    }
    for (const version of ['6.18', '7.3']) {
      assert.deepEqual(rows.filter(e => e.version === version).map(e => e.bbr), variant === 'both' ? ['bbrv1', 'bbrv3'] : [variant]);
    }
  }
  for (const version of ['6.12', '7.0', '7.2']) {
    assert.throws(() => buildMatrix([version], [profiles[0]], 'bbrv1', () => sha), /BBRv1 is not supported/);
  }
  assert.deepEqual(buildMatrix(['6.18', '7.3'], [profiles[0]], 'bbrv1', () => sha).map(e => e.bbr), ['bbrv1', 'bbrv1']);
});

test('unknown BBR choices and invalid source commits are rejected', () => {
  assert.throws(() => buildMatrix(versions, profiles, 'v2', () => sha), /Invalid BBR/);
  assert.throws(() => buildMatrix(versions, profiles, 'both', () => ''), /source SHA/);
});
