import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { mkdtemp, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import {
  parseCanonicalJson,
  projectRoot,
  runChecked,
  sourceLock,
  toolRoot,
  validatePortableRelativePaths,
  withSelectedCafetera,
} from './source.mjs';
import './source.test.mjs';

const classPaths = Object.freeze([
  'src',
  'modules/system/actionflow/src',
  'modules/system/action_host/src',
  'modules/system/agentspec/src',
  'modules/system/cafops/src',
  'modules/system/cafops/native-src',
  'modules/system/cli_surface/src',
  'modules/system/cml_authoring/src',
  'modules/system/effect_policy/src',
  'modules/system/generated_artifact_lineage/src',
  'modules/system/headless/src',
  'modules/system/infra_profile/src',
  'modules/system/infra_provider_binding/src',
  'modules/system/ops_intent/src',
  'modules/system/process_adapter_runtime/src',
  'modules/system/process_adapter_runtime/native-src',
  'modules/system/tool_plan/src',
  'modules/system/test_strategy/src',
]);
const haxeLibraryPaths = Object.freeze([
  'haxe_libraries/html-entities.hxml',
  'haxe_libraries/tink_anon.hxml',
  'haxe_libraries/tink_core.hxml',
  'haxe_libraries/tink_hxx.hxml',
  'haxe_libraries/tink_macro.hxml',
  'haxe_libraries/tink_parse.hxml',
]);
const proofInputPaths = Object.freeze([
  'check.mjs',
  'source.mjs',
  'source.test.mjs',
  'surface-inventory.json',
  'src/gamecarry/cafops/compat/CompatibilityMain.hx',
  'src/gamecarry/cafops/compat/ContractShape.hx',
  'src/gamecarry/cafops/compat/ContractShapeWireProbe.hx',
  'src/gamecarry/cafops/compat/ProcessCompatibilityMain.hx',
]);

function sha256(value) {
  return createHash('sha256').update(value).digest('hex');
}

async function proofInputs() {
  const inputs = [];
  for (const relative of proofInputPaths) {
    const bytes = await readFile(path.join(toolRoot, relative));
    inputs.push({ path: relative, sha256: sha256(bytes) });
  }
  return inputs;
}

async function haxeLibraries() {
  const inputs = [];
  for (const relative of haxeLibraryPaths) {
    const bytes = await readFile(path.join(projectRoot, relative));
    inputs.push({ path: relative, sha256: sha256(bytes) });
  }
  return inputs;
}

function validateSurfaceInventory(inventory) {
  assert.deepEqual(Object.keys(inventory), [
    'schema',
    'cafeteraRevision',
    'surfaces',
  ]);
  assert.equal(inventory.schema, 'gamecarry.cafetera-surface-inventory@1');
  assert.equal(inventory.cafeteraRevision, sourceLock.gitRevision);
  assert.ok(Array.isArray(inventory.surfaces) && inventory.surfaces.length > 0);
  const ids = new Set();
  for (const surface of inventory.surfaces) {
    assert.deepEqual(Object.keys(surface), [
      'id',
      'implementationStatus',
      'documentationStatus',
      'sourceRefs',
      'testRefs',
      'docRefs',
      'consumerDisposition',
    ]);
    assert.match(surface.id, /^[a-z0-9]+(?:-[a-z0-9]+)*$/u);
    assert.equal(ids.has(surface.id), false);
    ids.add(surface.id);
    assert.ok(
      [
        'implemented',
        'implemented-narrow-contract',
        'implemented-no-effect-schemas',
        'absent',
        'docs-only',
      ].includes(surface.implementationStatus),
    );
    assert.ok(
      [
        'current',
        'deferred',
        'partly-stale',
        'partly-stale-first-implementation-posture',
        'mismatched-provider-binding-posture',
        'mismatched-action-host-posture',
        'mismatched-spec-only-posture',
      ].includes(surface.documentationStatus),
    );
    for (const refs of [
      surface.sourceRefs,
      surface.testRefs,
      surface.docRefs,
    ]) {
      assert.ok(Array.isArray(refs));
      for (const ref of refs) {
        assert.equal(path.posix.isAbsolute(ref), false);
        assert.equal(ref.split('/').includes('..'), false);
      }
    }
    assert.ok(surface.consumerDisposition.length > 0);
  }
}

await withSelectedCafetera(async (sourceRoot, sourceManifest) => {
  const surfaceInventoryText = await readFile(
    path.join(toolRoot, 'surface-inventory.json'),
    'utf8',
  );
  const surfaceInventory = parseCanonicalJson(surfaceInventoryText);
  validateSurfaceInventory(surfaceInventory);
  const referencedPaths = new Set();
  for (const surface of surfaceInventory.surfaces) {
    for (const ref of [
      ...surface.sourceRefs,
      ...surface.testRefs,
      ...surface.docRefs,
    ]) {
      referencedPaths.add(ref);
    }
  }
  const validatedReferences = validatePortableRelativePaths([
    ...referencedPaths,
  ]);
  const selectedPaths = new Set(sourceManifest.map((entry) => entry.path));
  for (const ref of validatedReferences) {
    assert.equal(
      selectedPaths.has(ref),
      true,
      `Surface evidence is not in the selected Git tree: ${ref}.`,
    );
    await readFile(path.join(sourceRoot, ref));
  }

  const haxeArgs = ['-lib', 'tink_hxx', '-cp', path.join(toolRoot, 'src')];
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
  const changedWireValue = runChecked(
    'haxe',
    [
      ...haxeArgs.slice(0, -3),
      '-D',
      'gamecarry_cafops_changed_wire_probe',
      ...haxeArgs.slice(-3),
    ],
    { env: environment },
  );
  assert.notEqual(
    changedWireValue,
    first,
    'Changing only an enum-abstract wire value did not change compatibility output.',
  );
  assert.match(first, /constant=string\("stable"\)/u);
  assert.match(changedWireValue, /constant=string\("changed"\)/u);

  const processFixtureRoot = await mkdtemp(
    path.join(tmpdir(), 'gamecarry-cafetera-process-compat-'),
  );
  let processOutput;
  try {
    const processProgram = path.join(processFixtureRoot, 'main.js');
    const processArgs = ['-lib', 'hxnodejs', '-cp', path.join(toolRoot, 'src')];
    for (const relative of classPaths) {
      processArgs.push('-cp', path.join(sourceRoot, relative));
    }
    processArgs.push(
      '--macro',
      'nullSafety("caf", Strict)',
      '--main',
      'gamecarry.cafops.compat.ProcessCompatibilityMain',
      '-js',
      processProgram,
    );
    runChecked('haxe', processArgs, { env: environment });
    const firstProcessOutput = runChecked('node', [processProgram], {
      env: environment,
    });
    runChecked('haxe', processArgs, { env: environment });
    processOutput = runChecked('node', [processProgram], { env: environment });
    assert.equal(
      processOutput,
      firstProcessOutput,
      'Cold Cafetera process compatibility output changed.',
    );
  } finally {
    await rm(processFixtureRoot, { force: true, recursive: true });
  }

  const proofManifest = {
    schema: 'gamecarry.cafetera-compatibility-proof@1',
    source: {
      sourceId: sourceLock.sourceId,
      gitRevision: sourceLock.gitRevision,
      gitTree: sourceLock.gitTree,
      haxeVersion: sourceLock.haxeVersion,
    },
    classPaths,
    haxeLibraries: await haxeLibraries(),
    proofInputs: await proofInputs(),
    compilerOutput: first,
    processCompilerOutput: processOutput,
  };
  const fixtureSha256 = sha256(`${JSON.stringify(proofManifest)}\n`);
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
