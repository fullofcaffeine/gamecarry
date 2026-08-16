import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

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
  fileURLToPath(new URL('../../../node_modules/.bin/tsc', import.meta.url)),
  [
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
  fileURLToPath(new URL('../../../node_modules/.bin/tsc', import.meta.url)),
  [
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
