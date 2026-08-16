import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const packageRoot = fileURLToPath(new URL('../', import.meta.url));
const fixtures = [
  {
    directory: 'wrong-root-signature',
    failure: 'A root component with an input unexpectedly compiled.',
    diagnostic:
      /\(_value : String\) -> genes\.react\.Element should be \(\) -> genes\.react\.Element/,
  },
  {
    directory: 'raw-local-document',
    failure: 'Application code constructed an app-local file capability.',
    diagnostic:
      /Cannot access private constructor of expohx\.document\.LocalDocument/,
  },
];

for (const fixture of fixtures) {
  const outputRoot = mkdtempSync(path.join(tmpdir(), 'expo-hx-negative-'));
  const result = spawnSync(
    'haxe',
    [
      '-lib',
      'genes-ts',
      '-cp',
      'src',
      '-cp',
      `test/negative/${fixture.directory}`,
      '-main',
      'Bad',
      '-js',
      path.join(outputRoot, 'ignored.js'),
    ],
    { cwd: packageRoot, encoding: 'utf8' },
  );
  const output = `${result.stdout ?? ''}${result.stderr ?? ''}`;

  assert.notEqual(result.status, 0, fixture.failure);
  assert.match(
    output,
    fixture.diagnostic,
    `The ${fixture.directory} fixture failed unexpectedly:\n${output}`,
  );
  rmSync(outputRoot, { force: true, recursive: true });
}

console.log('Verified fail-closed Expo root and file-capability fixtures.');
