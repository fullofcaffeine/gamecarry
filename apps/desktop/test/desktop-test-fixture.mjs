import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

export const desktopPackageRoot = fileURLToPath(
  new URL('../', import.meta.url),
);

const fixtureMarker = 'GAMECARRY_DESKTOP_FIXTURE ';

function run(command, args, options) {
  return new Promise((resolve, reject) => {
    const child = spawn(command, args, options);
    let stdout = '';
    let stderr = '';
    child.stdout.setEncoding('utf8');
    child.stderr.setEncoding('utf8');
    child.stdout.on('data', (chunk) => {
      stdout += chunk;
    });
    child.stderr.on('data', (chunk) => {
      stderr += chunk;
    });
    const timer = setTimeout(() => child.kill('SIGKILL'), 45_000);
    child.once('error', reject);
    child.once('exit', (code, signal) => {
      clearTimeout(timer);
      resolve({ code, signal, stdout, stderr });
    });
  });
}

/** Builds one synthetic bundle through the Haxe-owned worker fixture. */
export async function prepareDesktopWorkerFixture(root) {
  const result = await run(
    process.execPath,
    [
      path.join(desktopPackageRoot, 'dist-electron/prepare-worker-fixture.cjs'),
      root,
    ],
    {
      cwd: path.resolve(desktopPackageRoot, '../../packages/platform-node'),
      env: process.env,
      stdio: ['ignore', 'pipe', 'pipe'],
    },
  );
  assert.deepEqual(
    { code: result.code, signal: result.signal },
    { code: 0, signal: null },
    result.stderr,
  );
  const line = result.stdout
    .split(/\r?\n/u)
    .find((candidate) => candidate.startsWith(fixtureMarker));
  assert.notEqual(line, undefined, result.stderr);
  return JSON.parse(line.slice(fixtureMarker.length));
}
