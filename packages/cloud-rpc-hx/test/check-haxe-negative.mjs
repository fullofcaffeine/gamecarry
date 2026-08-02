import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';

const result = spawnSync(
  'haxe',
  [
    '-cp',
    '../contracts-hx/src',
    '-cp',
    'test-negative',
    '--main',
    'gamecarry.cloud.rpc.test.InvalidCloudContracts',
    '--interp',
  ],
  { cwd: new URL('../', import.meta.url), encoding: 'utf8' },
);

assert.notEqual(
  result.status,
  0,
  'invalid Haxe cloud contracts unexpectedly compiled',
);
assert.match(result.stderr, /String should be Int/);
assert.match(result.stderr, /expectedManifestDigest/);

console.log(
  'Haxe rejects malformed cloud contract values before Genes emission',
);
