import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const generated = await readFile(
  new URL(
    '../src-gen/gamecarry/auth/adapter/betterauth/BetterAuthSessionBridge.ts',
    import.meta.url,
  ),
  'utf8',
);

for (const name of [
  'anonymous',
  'rejected',
  'isAnonymous',
  'isAuthenticated',
  'rejectionCode',
  'principalId',
  'authenticationSnapshot',
  'fromVerified',
]) {
  assert.match(
    generated,
    new RegExp(`export function ${name}\\(`),
    `${name} must remain a direct ESM function`,
  );
}

assert.doesNotMatch(generated, /class BetterAuthSessionBridge/);
assert.doesNotMatch(generated, /BetterAuthSessionBridge_Fields_/);
assert.doesNotMatch(generated, /setHxClass\([^\n]*BetterAuthSessionBridge/);
assert.match(generated, /Number\.isFinite\(createdAtMs\)/);
assert.match(generated, /"kind": "authenticated"/);
assert.doesNotMatch(generated, /AuthenticationState\.Authenticated/);

process.stdout.write(
  'Verified direct, class-free Better Auth bridge output.\n',
);
