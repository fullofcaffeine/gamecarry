import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

// Node starts the compiler's own file. The `.bin/tsc` wrapper is a shell script,
// and Windows cannot start it.
const typeScriptCompiler = fileURLToPath(
  new URL('../../../node_modules/typescript/bin/tsc', import.meta.url),
);

const declarations = readFileSync(
  new URL(
    '../dist/gamecarry/engine/bundle/BundleInspectionTypes.d.ts',
    import.meta.url,
  ),
  'utf8',
);

const verificationDeclarations = readFileSync(
  new URL(
    '../dist/gamecarry/engine/bundle/BundleVerificationTypes.d.ts',
    import.meta.url,
  ),
  'utf8',
);

const operationTimelineDeclarations = readFileSync(
  new URL(
    '../dist/gamecarry/engine/operation/OperationTimeline.d.ts',
    import.meta.url,
  ),
  'utf8',
);

const operationTypeDeclarations = readFileSync(
  new URL(
    '../dist/gamecarry/engine/operation/OperationTypes.d.ts',
    import.meta.url,
  ),
  'utf8',
);

const pluginFixtureDeclarations = readFileSync(
  new URL(
    '../dist/gamecarry/engine/plugin/PluginFixtureHarness.d.ts',
    import.meta.url,
  ),
  'utf8',
);

assert.match(
  declarations,
  /export type BundleInspectionSummary = Readonly</,
  'the generated summary must be a read-only type',
);
assert.doesNotMatch(
  declarations,
  /class BundleInspectionSummary/,
  'the generated summary must not expose a class constructor',
);

assert.match(
  verificationDeclarations,
  /export type BundleVerificationSummary = Readonly</,
  'the generated verification summary must be a read-only type',
);
assert.doesNotMatch(
  verificationDeclarations,
  /class BundleVerificationSummary/,
  'the generated verification summary must not expose a class constructor',
);

const result = spawnSync(
  process.execPath,
  [
    typeScriptCompiler,
    '--strict',
    '--noEmit',
    '--target',
    'ES2022',
    '--module',
    'NodeNext',
    '--moduleResolution',
    'NodeNext',
    '--types',
    'node',
    'test-negative-ts/BundleInspectionSummary.ts',
  ],
  { cwd: new URL('../', import.meta.url), encoding: 'utf8' },
);

assert.ifError(result.error);
assert.notEqual(
  result.status,
  0,
  'the writable/class-constructor summary fixture compiled',
);
const diagnostic = `${result.stdout}${result.stderr}`;
assert.match(
  diagnostic,
  /Cannot assign to 'manifestDigest' because it is a read-only property/,
);
assert.match(
  diagnostic,
  /Cannot assign to 'entryPaths' because it is a read-only property/,
);
assert.match(
  diagnostic,
  /only refers to a type, but is being used as a value here/,
);

console.log(
  'Generated TypeScript exposes a read-only bundle inspection summary with no class constructor',
);

const verificationResult = spawnSync(
  process.execPath,
  [
    typeScriptCompiler,
    '--strict',
    '--noEmit',
    '--target',
    'ES2022',
    '--module',
    'NodeNext',
    '--moduleResolution',
    'NodeNext',
    '--types',
    'node',
    'test-negative-ts/BundleVerificationSummary.ts',
  ],
  { cwd: new URL('../', import.meta.url), encoding: 'utf8' },
);

assert.ifError(verificationResult.error);
assert.notEqual(
  verificationResult.status,
  0,
  'the writable/class-constructor verification summary fixture compiled',
);
const verificationDiagnostic = `${verificationResult.stdout}${verificationResult.stderr}`;
assert.match(
  verificationDiagnostic,
  /Cannot assign to 'receiptDigest' because it is a read-only property/,
);
assert.match(
  verificationDiagnostic,
  /Cannot assign to 'receipt' because it is a read-only property/,
);
assert.match(
  verificationDiagnostic,
  /only refers to a type, but is being used as a value here/,
);

console.log(
  'Generated TypeScript exposes a read-only bundle verification summary with no class constructor',
);

assert.match(
  operationTimelineDeclarations,
  /export type OperationTimelineSnapshot = Readonly</,
  'the generated operation timeline must be a read-only type',
);
assert.doesNotMatch(
  operationTimelineDeclarations,
  /class OperationTimelineSnapshot/,
  'the generated operation timeline must not expose a class constructor',
);

const operationTimelineResult = spawnSync(
  process.execPath,
  [
    typeScriptCompiler,
    '--strict',
    '--noEmit',
    '--target',
    'ES2022',
    '--module',
    'NodeNext',
    '--moduleResolution',
    'NodeNext',
    '--types',
    'node',
    'test-negative-ts/OperationTimelineSnapshot.ts',
  ],
  { cwd: new URL('../', import.meta.url), encoding: 'utf8' },
);

assert.ifError(operationTimelineResult.error);
assert.notEqual(
  operationTimelineResult.status,
  0,
  'the writable/class-constructor operation timeline fixture compiled',
);
const operationTimelineDiagnostic = `${operationTimelineResult.stdout}${operationTimelineResult.stderr}`;
assert.match(
  operationTimelineDiagnostic,
  /Cannot assign to 'operationId' because it is a read-only property/,
);
assert.match(
  operationTimelineDiagnostic,
  /Property 'push' does not exist on type 'readonly OperationEvent\[\]'/,
);
assert.match(
  operationTimelineDiagnostic,
  /only refers to a type, but is being used as a value here/,
);

console.log(
  'Generated TypeScript exposes a read-only operation timeline with no class constructor',
);

assert.match(
  operationTypeDeclarations,
  /export type BundleVerificationOperationSummary = Readonly/,
  'the generated operation summary must be a read-only type',
);
assert.doesNotMatch(
  operationTypeDeclarations,
  /class BundleVerificationOperationSummary/,
  'the generated operation summary must not expose a class constructor',
);

const operationSummaryResult = spawnSync(
  process.execPath,
  [
    typeScriptCompiler,
    '--strict',
    '--noEmit',
    '--target',
    'ES2022',
    '--module',
    'NodeNext',
    '--moduleResolution',
    'NodeNext',
    '--types',
    'node',
    'test-negative-ts/BundleVerificationOperationSummary.ts',
  ],
  { cwd: new URL('../', import.meta.url), encoding: 'utf8' },
);

assert.ifError(operationSummaryResult.error);
assert.notEqual(
  operationSummaryResult.status,
  0,
  'the writable/class-constructor operation summary fixture compiled',
);
const operationSummaryDiagnostic = `${operationSummaryResult.stdout}${operationSummaryResult.stderr}`;
assert.match(
  operationSummaryDiagnostic,
  /Cannot assign to 'receipt' because it is a read-only property/,
);
assert.match(
  operationSummaryDiagnostic,
  /only refers to a type, but is being used as a value here/,
);

console.log(
  'Generated TypeScript exposes a read-only operation summary with no class constructor',
);

assert.match(
  pluginFixtureDeclarations,
  /export type PluginFixtureRequest = Readonly/,
  'the generated plugin fixture request must be read-only',
);
assert.match(
  pluginFixtureDeclarations,
  /export type PluginFixtureDryRunReport = Readonly<[\s\S]*formatVersion: 'gamecarry\.plugin-fixture-report@1';[\s\S]*executed: false;/,
  'the generated report must keep its exact schema and non-executing literals',
);
assert.match(
  pluginFixtureDeclarations,
  /receiptRequirements: readonly PluginFixtureReceiptRequirement\[\];/,
  'the generated receipt checklist must be read-only',
);
assert.match(
  pluginFixtureDeclarations,
  /export type PluginFixtureArtifact = Readonly/,
  'the generated plugin fixture artifact must be read-only',
);

const pluginFixtureResult = spawnSync(
  process.execPath,
  [
    typeScriptCompiler,
    '--strict',
    '--noEmit',
    '--target',
    'ES2022',
    '--module',
    'NodeNext',
    '--moduleResolution',
    'NodeNext',
    '--types',
    'node',
    'test-negative-ts/PluginFixtureDryRunReport.ts',
  ],
  { cwd: new URL('../', import.meta.url), encoding: 'utf8' },
);

assert.ifError(pluginFixtureResult.error);
assert.notEqual(
  pluginFixtureResult.status,
  0,
  'the writable plugin fixture report compiled',
);
const pluginFixtureDiagnostic = `${pluginFixtureResult.stdout}${pluginFixtureResult.stderr}`;
assert.match(
  pluginFixtureDiagnostic,
  /Cannot assign to 'executed' because it is a read-only property/,
);
assert.match(
  pluginFixtureDiagnostic,
  /Property 'push' does not exist on type 'readonly .+\[\]'/,
);
assert.match(
  pluginFixtureDiagnostic,
  /Cannot assign to 'canonicalReport' because it is a read-only property/,
);

console.log(
  'Generated TypeScript exposes a read-only, explicitly non-executing plugin fixture report',
);
