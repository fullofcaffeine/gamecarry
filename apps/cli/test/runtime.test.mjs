import assert from 'node:assert/strict';
import { execFile } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { promisify } from 'node:util';
import test from 'node:test';

const execFileAsync = promisify(execFile);
const entrypoint = fileURLToPath(new URL('../dist/index.js', import.meta.url));

test('version --json executes the Haxe-authored tink_cli command', async () => {
  const { stdout, stderr } = await execFileAsync(
    process.execPath,
    [entrypoint, 'version', '--json'],
    { encoding: 'utf8' },
  );

  assert.equal(stderr, '');
  assert.deepEqual(JSON.parse(stdout), {
    product: 'GameCarry',
    schemaVersion: 'gamecarry.version@1',
    version: '0.0.0',
  });
});
