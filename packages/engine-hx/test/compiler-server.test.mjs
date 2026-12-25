import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readdir, readFile } from 'node:fs/promises';
import net from 'node:net';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

import { haxeCommand } from '../../../tools/haxe-command.mjs';

const packageRoot = fileURLToPath(new URL('../', import.meta.url));

async function filesUnder(root, relativeDirectory = '') {
  const directory = path.join(root, relativeDirectory);
  const entries = await readdir(directory, { withFileTypes: true });
  const files = [];
  for (const entry of entries) {
    const relative = path.join(relativeDirectory, entry.name);
    if (entry.isDirectory()) files.push(...(await filesUnder(root, relative)));
    else if (entry.isFile()) files.push(relative.replaceAll(path.sep, '/'));
  }
  return files;
}

async function outputManifest() {
  const roots = ['src-gen', 'classic-gen'];
  const records = [];
  for (const root of roots) {
    const absoluteRoot = path.join(packageRoot, root);
    for (const file of (await filesUnder(absoluteRoot)).sort()) {
      records.push({
        path: `${root}/${file}`,
        sha256: createHash('sha256')
          .update(await readFile(path.join(absoluteRoot, file)))
          .digest('hex'),
      });
    }
  }
  return records;
}

async function availablePort() {
  const probe = net.createServer();
  await new Promise((resolve, reject) => {
    probe.once('error', reject);
    probe.listen(0, '127.0.0.1', resolve);
  });
  const address = probe.address();
  assert(address && typeof address === 'object');
  await new Promise((resolve, reject) =>
    probe.close((error) => (error ? reject(error) : resolve())),
  );
  return address.port;
}

async function waitForServer(port, server) {
  const deadline = Date.now() + 10_000;
  while (Date.now() < deadline) {
    assert.equal(server.exitCode, null, 'the owned Haxe server exited early');
    const connected = await new Promise((resolve) => {
      const socket = net.createConnection({ host: '127.0.0.1', port });
      socket.once('connect', () => {
        socket.destroy();
        resolve(true);
      });
      socket.once('error', () => resolve(false));
    });
    if (connected) return;
    await new Promise((resolve) => setTimeout(resolve, 25));
  }
  throw new Error('Timed out while starting the owned Haxe server');
}

async function compileOnServer(port, hxml) {
  const child = spawn(
    ...haxeCommand(['--connect', `127.0.0.1:${port}`, hxml]),
    {
      cwd: packageRoot,
      stdio: ['ignore', 'pipe', 'pipe'],
    },
  );
  let output = '';
  child.stdout.on('data', (chunk) => (output += chunk));
  child.stderr.on('data', (chunk) => (output += chunk));
  const code = await new Promise((resolve) => child.once('exit', resolve));
  assert.equal(code, 0, output);
}

async function stopServer(server) {
  if (server.exitCode !== null) return;
  server.kill('SIGTERM');
  await Promise.race([
    new Promise((resolve) => server.once('exit', resolve)),
    new Promise((resolve) => setTimeout(resolve, 2_000)),
  ]);
  if (server.exitCode === null) server.kill('SIGKILL');
}

const cold = await outputManifest();
const port = await availablePort();
const server = spawn(...haxeCommand(['--wait', `${port}`]), {
  cwd: packageRoot,
  stdio: 'ignore',
});

try {
  await waitForServer(port, server);
  await compileOnServer(port, 'build.hxml');
  await compileOnServer(port, 'build-classic.hxml');
  assert.deepEqual(
    await outputManifest(),
    cold,
    'warm compiler-server output differs from the cold build',
  );
  console.log('Cold and warm compiler-server output are byte-identical');
} finally {
  await stopServer(server);
}
