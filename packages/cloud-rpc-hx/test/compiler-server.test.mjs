import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import {
  mkdir,
  mkdtemp,
  readFile,
  readdir,
  realpath,
  rm,
  writeFile,
} from 'node:fs/promises';
import os from 'node:os';
import net from 'node:net';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const packageRoot = fileURLToPath(new URL('../', import.meta.url));
const fixtureRoot = path.join(packageRoot, 'test', 'compiler-server-fixtures');

async function filesUnder(root, relativeDirectory = '') {
  const absoluteDirectory = path.join(root, relativeDirectory);
  const entries = await readdir(absoluteDirectory, { withFileTypes: true });
  const files = [];

  for (const entry of entries) {
    const relative = path.join(relativeDirectory, entry.name);
    if (entry.isDirectory()) files.push(...(await filesUnder(root, relative)));
    else if (entry.isFile()) files.push(relative.replaceAll(path.sep, '/'));
  }

  return files;
}

async function manifest(root) {
  const files = (await filesUnder(root)).sort();
  return Promise.all(
    files.map(async (relative) => ({
      path: relative,
      sha256: createHash('sha256')
        .update(await readFile(path.join(root, relative)))
        .digest('hex'),
    })),
  );
}

async function packageManifest() {
  const files = [
    ...(await filesUnder(path.join(packageRoot, 'ts-gen'))).map(
      (file) => `ts-gen/${file}`,
    ),
    ...(await filesUnder(path.join(packageRoot, 'classic-gen'))).map(
      (file) => `classic-gen/${file}`,
    ),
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

async function runHaxe(hxml, { port, shouldFail = false } = {}) {
  const args = port ? ['--connect', `127.0.0.1:${port}`, hxml] : [hxml];
  const child = spawn('haxe', args, {
    cwd: packageRoot,
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  let output = '';
  child.stdout.on('data', (chunk) => (output += chunk));
  child.stderr.on('data', (chunk) => (output += chunk));
  const code = await new Promise((resolve) => child.once('exit', resolve));
  if (shouldFail)
    assert.notEqual(code, 0, 'invalid fixture unexpectedly passed');
  else assert.equal(code, 0, output);
  return output;
}

async function writeFixtureProject(tempRoot, projectName, sourceName) {
  const projectRoot = path.join(tempRoot, projectName);
  const sourceRoot = path.join(projectRoot, 'src', 'servercase');
  await mkdir(sourceRoot, { recursive: true });
  const source = await readFile(path.join(fixtureRoot, sourceName), 'utf8');
  const sourcePath = path.join(sourceRoot, 'Surface.hx');
  await writeFile(sourcePath, source);
  return { projectRoot, sourcePath };
}

async function writeBuild(projectRoot, name, outputRoot, profile) {
  await mkdir(outputRoot, { recursive: true });
  const isTypeScript = profile === 'ts';
  const output = path.join(outputRoot, isTypeScript ? 'index.ts' : 'index.js');
  const hxml = [
    '-lib genes-ts',
    `-cp ${path.join(packageRoot, 'src')}`,
    `-cp ${path.join(projectRoot, 'src')}`,
    "--macro include('servercase')",
    `-js ${output}`,
    ...(isTypeScript ? ['-D genes.ts'] : ['-D dts', '-D js-es=6']),
    // Haxe 4 selects its native typed-module cache by compilation signature,
    // not by classpath identity. Keep the two intentionally same-named source
    // projects in separate Haxe caches so this fixture detects leaked Genes
    // macro state instead of exercising an upstream Haxe cache collision.
    `-D gamecarry_rpc_server_fixture=${path.basename(projectRoot)}`,
    '-debug',
    '',
  ].join('\n');
  const hxmlPath = path.join(projectRoot, `${name}-${profile}.hxml`);
  await writeFile(hxmlPath, hxml);
  return hxmlPath;
}

const packageCold = await packageManifest();
const tempRoot = await realpath(
  await mkdtemp(path.join(os.tmpdir(), 'gamecarry-rpc-server-')),
);
const port = await availablePort();
const server = spawn('haxe', ['--wait', `${port}`], {
  cwd: packageRoot,
  stdio: 'ignore',
});

try {
  const projectA = await writeFixtureProject(
    tempRoot,
    'project-a',
    path.join('project-a', 'Surface.hx'),
  );
  const projectB = await writeFixtureProject(
    tempRoot,
    'project-b',
    path.join('project-b', 'Surface.hx'),
  );

  const builds = {};
  for (const [projectKey, project] of [
    ['a', projectA],
    ['b', projectB],
  ]) {
    for (const profile of ['ts', 'classic']) {
      for (const temperature of ['cold', 'warm']) {
        const outputRoot = path.join(
          project.projectRoot,
          `${temperature}-${profile}`,
        );
        builds[`${projectKey}-${temperature}-${profile}`] = {
          hxml: await writeBuild(
            project.projectRoot,
            temperature,
            outputRoot,
            profile,
          ),
          outputRoot,
        };
      }
    }
  }

  for (const projectKey of ['a', 'b']) {
    for (const profile of ['ts', 'classic']) {
      await runHaxe(builds[`${projectKey}-cold-${profile}`].hxml);
    }
  }

  await waitForServer(port, server);
  await runHaxe('build-ts.hxml', { port });
  await runHaxe('build-classic.hxml', { port });
  assert.deepEqual(
    await packageManifest(),
    packageCold,
    'package warm output differed from its cold output',
  );

  for (const projectKey of ['a', 'b']) {
    for (const profile of ['ts', 'classic']) {
      const cold = builds[`${projectKey}-cold-${profile}`];
      const warm = builds[`${projectKey}-warm-${profile}`];
      await runHaxe(warm.hxml, { port });
      assert.deepEqual(
        await manifest(warm.outputRoot),
        await manifest(cold.outputRoot),
        `project ${projectKey} ${profile} warm output differed from cold`,
      );
    }
  }

  const warmABeforeFailure = {
    ts: await manifest(builds['a-warm-ts'].outputRoot),
    classic: await manifest(builds['a-warm-classic'].outputRoot),
  };
  await writeFile(
    projectA.sourcePath,
    'package servercase; class Surface { static function broken( {',
  );
  for (const profile of ['ts', 'classic']) {
    const warm = builds[`a-warm-${profile}`];
    await runHaxe(warm.hxml, { port, shouldFail: true });
    assert.deepEqual(
      await manifest(warm.outputRoot),
      warmABeforeFailure[profile],
      `failed ${profile} compile changed the accepted output tree`,
    );
  }

  const repairedSource = await readFile(
    path.join(fixtureRoot, 'project-a', 'Surface.repaired.hx'),
    'utf8',
  );
  await writeFile(projectA.sourcePath, repairedSource);

  for (const profile of ['ts', 'classic']) {
    const repairedColdRoot = path.join(
      projectA.projectRoot,
      `repaired-cold-${profile}`,
    );
    const repairedColdHxml = await writeBuild(
      projectA.projectRoot,
      'repaired-cold',
      repairedColdRoot,
      profile,
    );
    await runHaxe(repairedColdHxml);

    const warm = builds[`a-warm-${profile}`];
    await runHaxe(warm.hxml, { port });
    assert.deepEqual(
      await manifest(warm.outputRoot),
      await manifest(repairedColdRoot),
      `repaired project A ${profile} retained stale compiler-server facts`,
    );
  }

  const repairedTypeScript = await readFile(
    path.join(builds['a-warm-ts'].outputRoot, 'servercase', 'Surface.ts'),
    'utf8',
  );
  assert.match(repairedTypeScript, /input: number; output: boolean/);
  assert.doesNotMatch(repairedTypeScript, /\bdelete\b/);

  for (const profile of ['ts', 'classic']) {
    const coldB = builds[`b-cold-${profile}`];
    const warmB = builds[`b-warm-${profile}`];
    await runHaxe(warmB.hxml, { port });
    assert.deepEqual(
      await manifest(warmB.outputRoot),
      await manifest(coldB.outputRoot),
      `project B ${profile} was contaminated by project A's same-named edit`,
    );
  }

  const originalSource = await readFile(
    path.join(fixtureRoot, 'project-a', 'Surface.hx'),
    'utf8',
  );
  await writeFile(projectA.sourcePath, originalSource);
  for (const profile of ['ts', 'classic']) {
    const cold = builds[`a-cold-${profile}`];
    const warm = builds[`a-warm-${profile}`];
    await runHaxe(warm.hxml, { port });
    assert.deepEqual(
      await manifest(warm.outputRoot),
      await manifest(cold.outputRoot),
      `project A ${profile} did not recover its original exact output`,
    );
  }
} finally {
  server.kill('SIGTERM');
  await new Promise((resolve) => {
    if (server.exitCode !== null) resolve();
    else server.once('exit', resolve);
  });
  await rm(tempRoot, { recursive: true, force: true });
}

console.log(
  'cold/warm same-name projects, edits, deletion, rollback, maps, and profiles agree',
);
