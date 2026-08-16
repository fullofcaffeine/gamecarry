import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const packageRoot = fileURLToPath(new URL('../', import.meta.url));
const fixtures = [
  {
    name: 'wrong-press-callback',
    diagnostic: 'reactnativehx.PressEvent should be String',
  },
  {
    name: 'unknown-accessibility-role',
    diagnostic: 'String should be reactnativehx.AccessibilityRole',
  },
  {
    name: 'unknown-font-weight',
    diagnostic: 'String should be Null<reactnativehx.FontWeight>',
  },
];

for (const fixture of fixtures) {
  const result = spawnSync(
    'haxe',
    [
      '-lib',
      'genes-ts',
      '-cp',
      'src',
      '-cp',
      `test/negative/${fixture.name}`,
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
    `${fixture.name} unexpectedly compiled; the React Native contract widened.`,
  );
  assert.match(
    output,
    new RegExp(fixture.diagnostic.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')),
    `${fixture.name} failed for an unexpected reason:\n${output}`,
  );
}

console.log(
  `Verified ${fixtures.length} exact fail-closed React Native Haxe fixtures.`,
);
