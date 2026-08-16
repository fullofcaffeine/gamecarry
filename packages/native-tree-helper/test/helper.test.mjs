import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { startContainedTreeHelper } from '../host.mjs';

const packageRoot = fileURLToPath(new URL('../', import.meta.url));
const executable = path.join(
  packageRoot,
  'dist',
  process.platform === 'win32'
    ? 'contained-tree-helper.exe'
    : 'contained-tree-helper',
);
const fixture = JSON.parse(
  await readFile(
    new URL('./fixtures/protocol-v1.json', import.meta.url),
    'utf8',
  ),
);

function runHelper({ args = [], input = null } = {}) {
  return new Promise((resolve, reject) => {
    const child = spawn(executable, args, {
      cwd: packageRoot,
      env: {},
      stdio: ['pipe', 'pipe', 'pipe'],
    });
    const stdout = [];
    const stderr = [];
    child.stdout.on('data', (chunk) => stdout.push(chunk));
    child.stderr.on('data', (chunk) => stderr.push(chunk));
    child.once('error', reject);
    child.once('close', (code, signal) => {
      resolve({
        code,
        signal,
        stdout: Buffer.concat(stdout),
        stderr: Buffer.concat(stderr).toString('utf8'),
      });
    });
    child.stdin.end(input);
  });
}

function runFixedHost(input = null) {
  return new Promise((resolve, reject) => {
    const stdout = [];
    let session;
    try {
      session = startContainedTreeHelper(
        (chunk) => stdout.push(chunk),
        (reason) =>
          resolve({
            reason,
            stdout: Buffer.concat(stdout),
            session,
          }),
      );
      if (input == null) session.closeInput();
      else
        session.write(input, (problem) => {
          if (problem != null) reject(new Error(problem));
          else session.closeInput();
        });
    } catch (problem) {
      reject(problem);
    }
  });
}

test('the powerless helper emits the same fixed hello frame as Haxe', async () => {
  const result = await runFixedHost();
  assert.equal(result.reason, 'cleanExit');
  assert.equal(result.stdout.toString('hex'), fixture.helperHelloEmpty);
  assert.deepEqual(Object.keys(result.session).sort(), [
    'closeInput',
    'terminate',
    'write',
  ]);
  assert.equal('pid' in result.session, false);
  assert.equal('path' in result.session, false);
  assert.equal('process' in result.session, false);
});

test('arguments cannot select a root, executable mode, or command', async () => {
  const result = await runHelper({ args: ['--root', '/private/example'] });
  assert.equal(result.code, 64);
  assert.equal(result.stdout.length, 0);
  assert.equal(
    result.stderr,
    'contained tree helper accepts no command-line arguments\n',
  );
  assert.equal(result.stderr.includes('/private/example'), false);
});

test('protocol input cannot enable unfinished operations', async () => {
  const result = await runFixedHost(Buffer.from([0x43]));
  assert.equal(result.reason, 'helperDiagnostic');
  assert.equal(result.stdout.toString('hex'), fixture.helperHelloEmpty);
});
