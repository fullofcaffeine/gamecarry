import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const packageRoot = fileURLToPath(new URL('../', import.meta.url));
const fixtures = [
  {
    name: 'direct-principal-construction',
    diagnostic: 'Cannot access private constructor of gamecarry.auth.Principal',
  },
  {
    name: 'direct-context-construction',
    diagnostic:
      'Cannot access private constructor of gamecarry.auth.AuthenticatedContext',
  },
  {
    name: 'nullable-context',
    diagnostic: 'Null safety: Cannot access "principal" of a nullable value.',
  },
  {
    name: 'untrusted-factory',
    diagnostic: 'Cannot access private field authenticated',
  },
  {
    name: 'wrong-permission',
    diagnostic:
      'BillingPermission should be gamecarry.auth.gamecarry.GameCarryPermission',
  },
  {
    name: 'mutable-session-methods',
    diagnostic: 'has no field push',
  },
];

for (const fixture of fixtures) {
  const result = spawnSync(
    'haxe',
    [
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
    `${fixture.name} unexpectedly compiled; the trusted auth boundary widened.`,
  );
  assert.match(
    output,
    new RegExp(fixture.diagnostic.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')),
    `${fixture.name} failed for an unexpected reason:\n${output}`,
  );
}

console.log(
  `Verified ${fixtures.length} exact fail-closed Haxe authentication fixtures.`,
);
