import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import path from 'node:path';
import {
  runChecked,
  sourceLock,
  toolRoot,
  withSelectedCafetera,
} from './source.mjs';

assert.match(sourceLock.fixtureSha256, /^(?:PENDING|[0-9a-f]{64})$/u);

await withSelectedCafetera(async (sourceRoot) => {
  const classPaths = [
    'src',
    'modules/system/action_host/src',
    'modules/system/effect_policy/src',
    'modules/system/generated_artifact_lineage/src',
    'modules/system/infra_profile/src',
    'modules/system/infra_provider_binding/src',
    'modules/system/ops_intent/src',
    'modules/system/tool_plan/src',
  ];
  const haxeArgs = ['-cp', path.join(toolRoot, 'src')];
  for (const relative of classPaths) {
    haxeArgs.push('-cp', path.join(sourceRoot, relative));
  }
  haxeArgs.push(
    '--macro',
    'nullSafety("caf", Strict)',
    '--main',
    'gamecarry.cafops.compat.CompatibilityMain',
    '--interp',
  );

  const environment = { ...process.env };
  delete environment.HAXE_SERVER;
  const first = runChecked('haxe', haxeArgs, { env: environment });
  const second = runChecked('haxe', haxeArgs, { env: environment });
  assert.equal(second, first, 'Cold Cafetera compatibility output changed.');

  const fixtureSha256 = createHash('sha256').update(first).digest('hex');
  if (sourceLock.fixtureSha256 === 'PENDING') {
    process.stdout.write(`Cafetera fixture SHA-256: ${fixtureSha256}\n`);
    process.exitCode = 2;
  } else {
    assert.equal(
      fixtureSha256,
      sourceLock.fixtureSha256,
      'Cafetera compatibility fixture digest changed.',
    );
    process.stdout.write(
      `Verified Cafetera ${sourceLock.gitRevision} (${sourceLock.gitTree}) with fixture ${fixtureSha256}.\n`,
    );
  }
});
