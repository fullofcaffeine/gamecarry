import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const packageRoot = fileURLToPath(new URL('../', import.meta.url));
const result = spawnSync(
  'haxe',
  [
    '-lib',
    'genes-ts',
    '-cp',
    'src',
    '-cp',
    'test/negative/wrong-root-signature',
    '-main',
    'Bad',
    '--no-output',
  ],
  { cwd: packageRoot, encoding: 'utf8' },
);
const output = `${result.stdout ?? ''}${result.stderr ?? ''}`;

assert.notEqual(
  result.status,
  0,
  'A root component with an input unexpectedly compiled.',
);
assert.match(
  output,
  /\(_value : String\) -> genes\.react\.Element should be \(\) -> genes\.react\.Element/,
  `The invalid Expo root failed for an unexpected reason:\n${output}`,
);

console.log('Verified the fail-closed Expo root signature fixture.');
