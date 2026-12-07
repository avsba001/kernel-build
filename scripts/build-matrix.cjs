'use strict';
const { execFileSync } = require('node:child_process');
const variantsFor = (series, requested) => {
  if (!['both', 'bbrv1', 'bbrv3'].includes(requested)) throw new Error(`Invalid BBR selection: ${requested}`);
  if (series !== '6.18' && series !== '7.3') {
    if (requested === 'bbrv1') throw new Error(`BBRv1 is not supported for ${series}`);
    return ['bbrv3'];
  }
  return requested === 'both' ? ['bbrv1', 'bbrv3'] : [requested];
};

function buildMatrix(versions, profiles, requested, resolve) {
  return [...new Set(versions)].flatMap(version => {
    const variants = variantsFor(version, requested);
    const source_sha = resolve(version);
    if (!/^[a-f0-9]{40}$/.test(source_sha)) throw new Error(`Invalid XanMod source SHA for ${version}`);
    return [...new Set(profiles)].flatMap(profile => variants.map(bbr => ({ version, profile, bbr, source_sha })));
  });
}

if (require.main === module) {
  const [, , versions, profiles, requested] = process.argv;
  const repo = process.env.XANMOD_REPO || 'https://gitlab.com/xanmod/linux.git';
  const resolve = version => {
    const ref = `refs/heads/${version}`;
    const output = execFileSync('git', ['ls-remote', '--exit-code', '--heads', repo, ref], { encoding: 'utf8' });
    const [sha, returnedRef] = output.trim().split('\t');
    if (returnedRef !== ref) throw new Error(`Unexpected XanMod ref for ${version}`);
    return sha;
  };
  console.log(JSON.stringify(buildMatrix(JSON.parse(versions), JSON.parse(profiles), requested, resolve)));
}
module.exports = { buildMatrix, variantsFor };
