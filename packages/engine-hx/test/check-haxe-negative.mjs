import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

import { haxeCommand } from '../../../tools/haxe-command.mjs';

const fixtures = [
  ['ConstructExecution', /Cannot access private constructor/],
  ['ForgeExecutionId', /Cannot access private constructor/],
  ['ReadPrivateSession', /Cannot access private field sessions/],
  ['ReplaceEffectPayload', /Too many arguments/],
  ['MutateDiscoveryDefinition', /has no field push/],
  ['MutateTreeObservation', /has no field push/],
  ['ConstructTreeAdmission', /Cannot access private constructor/],
  ['ReadPrivateTreeAdmission', /has no field privateEvidence/],
  [
    'ProjectDecodedTreeObservation',
    /should be gamecarry\.engine\.plugin\.AdmittedTreeObservation/,
  ],
  ['MutateArtifactCandidateSet', /has no field push/],
  ['ConstructProcessAdmission', /Cannot access private constructor/],
  [
    'ProjectDecodedProcessObservation',
    /should be gamecarry\.engine\.plugin\.AdmittedProcessObservation/,
  ],
  ['MutateProcessAdmission', /cannot be accessed for writing/i],
];

for (const [name, expected] of fixtures) {
  const output = join(tmpdir(), `gamecarry-engine-negative-${name}.js`);
  const result = spawnSync(
    ...haxeCommand([
      '-lib',
      'genes-ts',
      '-lib',
      'tink_core',
      '-cp',
      '../contracts-hx/src',
      '-cp',
      'src',
      '-cp',
      'test-negative',
      '--main',
      `gamecarry.engine.plugin.negative.${name}`,
      '-js',
      output,
      '-D',
      'genes.ts',
    ]),
    { cwd: new URL('../', import.meta.url), encoding: 'utf8' },
  );

  assert.ifError(result.error);
  assert.notEqual(result.status, 0, `${name} unexpectedly compiled`);
  assert.match(
    result.stderr,
    expected,
    `${name} failed for an unexpected reason`,
  );
}

console.log(
  'Haxe rejects forged executions and admissions, decoded audit-data substitution, private authority access, replacement effect payloads, and discovery snapshot mutation',
);
