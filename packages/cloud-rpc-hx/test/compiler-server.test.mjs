import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readdir, readFile } from 'node:fs/promises';
import net from 'node:net';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const packageRoot = fileURLToPath(new URL('../', import.meta.url));

async function filesUnder(relativeDirectory) {
  const absoluteDirectory = path.join(packageRoot, relativeDirectory);
  const entries = await readdir(absoluteDirectory, { withFileTypes: true });
  const files = [];

  for (const entry of entries) {
    const relative = path.join(relativeDirectory, entry.name);
    if (entry.isDirectory()) files.push(...(await filesUnder(relative)));
    else if (entry.isFile()) files.push(relative.replaceAll(path.sep, '/'));
  }

  return files;
}

async function manifest() {
  const files = [
    ...(await filesUnder('ts-gen')),
    ...(await filesUnder('classic-gen')),
  ].sort();

  return Promise.all(
    files.map(async (relative) => ({
      path: relative,
      sha256: createHash('sha256')
        .update(await readFile(path.join(packageRoot, relative)))
        .digest('hex'),
    })),
  );
}

async function availablePort() {
  const server = net.createServer();
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(0, '127.0.0.1', resolve);
  });
  const address = server.address();
  assert(address && typeof address === 'object');
  const { port } = address;
  await new Promise((resolve, reject) =>
    server.close((error) => (error ? reject(error) : resolve())),
  );
  return port;
}

async function waitForServer(port, process) {
  const deadline = Date.now() + 10_000;
  while (Date.now() < deadline) {
    if (process.exitCode !== null)
      throw new Error(`Haxe server exited with ${process.exitCode}`);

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
  throw new Error('Timed out waiting for the owned Haxe server');
}

async function runConnected(port, hxml) {
  const child = spawn('haxe', ['--server-connect', `127.0.0.1:${port}`, hxml], {
    cwd: packageRoot,
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  let output = '';
  child.stdout.on('data', (chunk) => (output += chunk));
  child.stderr.on('data', (chunk) => (output += chunk));
  const code = await new Promise((resolve) => child.once('exit', resolve));
  assert.equal(code, 0, output);
}

const cold = await manifest();
const port = await availablePort();
const server = spawn('haxe', ['--server-listen', `127.0.0.1:${port}`], {
  cwd: packageRoot,
  stdio: 'ignore',
});

try {
  await waitForServer(port, server);
  for (let warmRun = 1; warmRun <= 2; warmRun += 1) {
    await runConnected(port, 'build-ts.hxml');
    await runConnected(port, 'build-classic.hxml');
    assert.deepEqual(
      await manifest(),
      cold,
      `warm compiler-server output ${warmRun} differed from cold output`,
    );
  }
} finally {
  server.kill('SIGTERM');
  await new Promise((resolve) => {
    if (server.exitCode !== null) resolve();
    else server.once('exit', resolve);
  });
}

console.log('cold and repeated warm compiler-server output agree');
