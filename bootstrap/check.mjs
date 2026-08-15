import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import {
  chmod,
  copyFile,
  lstat,
  mkdir,
  mkdtemp,
  readFile,
  readlink,
  realpath,
  readdir,
  rm,
  symlink,
  unlink,
  writeFile,
} from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const bootstrapRoot = fileURLToPath(new URL('./', import.meta.url));
const launcherPath = path.join(bootstrapRoot, 'cafops-bootstrap.sh');
const lockPath = path.join(bootstrapRoot, 'bootstrap.lock');
const bundlePath = path.join(bootstrapRoot, 'cafops-bootstrap.mjs');
const temporaryRoots = [];

function sha256(bytes) {
  return createHash('sha256').update(bytes).digest('hex');
}

function runLauncher(
  command,
  installRoot,
  launcher = launcherPath,
  environment = {},
) {
  return spawnSync('sh', [launcher, command], {
    cwd: bootstrapRoot,
    encoding: 'utf8',
    env: {
      ...process.env,
      ...environment,
      CAFOPS_BOOTSTRAP_ROOT: installRoot,
      CAFOPS_TEST_SECRET_CANARY: 'cafops-secret-canary-must-not-escape',
    },
  });
}

function runLauncherDirect(command, installRoot) {
  return spawnSync(launcherPath, [command], {
    cwd: bootstrapRoot,
    encoding: 'utf8',
    env: {
      ...process.env,
      CAFOPS_BOOTSTRAP_ROOT: installRoot,
    },
  });
}

function requireSuccess(result, label) {
  assert.equal(
    result.status,
    0,
    `${label} failed:\n${result.stdout}\n${result.stderr}`,
  );
}

async function makeTemporaryRoot(label) {
  const root = await mkdtemp(path.join(tmpdir(), `${label}-`));
  temporaryRoots.push(root);
  return root;
}

function parseLock(text) {
  const records = text
    .split('\n')
    .filter((line) => line.length > 0 && !line.startsWith('#'))
    .map((line) => line.split('\t'));
  const exactlyOne = (name) => {
    const matches = records.filter(([kind]) => kind === name);
    assert.equal(matches.length, 1, `expected one ${name} lock record`);
    return matches[0];
  };
  return {
    bundle: exactlyOne('bundle'),
    nodeVersion: exactlyOne('node-version')[1],
    platforms: records.filter(([kind]) => kind === 'platform'),
  };
}

async function inventory(root) {
  const entries = [];
  async function visit(current, relative) {
    const names = (await readdir(current)).sort();
    for (const name of names) {
      const absolute = path.join(current, name);
      const child = relative.length === 0 ? name : `${relative}/${name}`;
      const status = await lstat(absolute);
      if (status.isSymbolicLink()) {
        entries.push({ child, kind: 'link', target: await readlink(absolute) });
      } else if (status.isDirectory()) {
        entries.push({ child, kind: 'directory', mode: status.mode });
        await visit(absolute, child);
      } else {
        entries.push({
          child,
          kind: 'file',
          mode: status.mode,
          modified: status.mtimeMs,
          sha256: sha256(await readFile(absolute)),
          size: status.size,
        });
      }
    }
  }
  await visit(root, '');
  return entries;
}

async function buildConvergedFixture(root, lock) {
  root = await realpath(root);
  const [, bundleName, bundleSize, bundleSha] = lock.bundle;
  const selectedPlatform = process.platform;
  const selectedArchitecture = process.arch;
  assert.ok(['darwin', 'linux'].includes(selectedPlatform));
  assert.ok(['arm64', 'x64'].includes(selectedArchitecture));
  const platform = lock.platforms.find(
    ([, os, architecture]) =>
      os === selectedPlatform && architecture === selectedArchitecture,
  );
  assert.ok(platform, 'current test platform is not in bootstrap.lock');
  assert.equal(
    sha256(await readFile(process.execPath)),
    platform[7],
    'test Node executable does not match the platform lock',
  );
  const nodeDirectory = path.join(
    root,
    'versions',
    `node-v${lock.nodeVersion}-${selectedPlatform}-${selectedArchitecture}`,
  );
  const bundleDirectory = path.join(
    root,
    'versions',
    `cafops-bootstrap-${bundleSha}`,
  );
  const releaseId = `node-${lock.nodeVersion}-${selectedPlatform}-${selectedArchitecture}-bundle-${bundleSha.slice(0, 16)}-launcher-v2`;
  const releaseDirectory = path.join(root, 'releases', releaseId);
  await mkdir(path.join(nodeDirectory, 'bin'), { recursive: true });
  await symlink(process.execPath, path.join(nodeDirectory, 'bin', 'node'));
  await writeFile(
    path.join(nodeDirectory, '.cafops-source-sha256'),
    `${platform[5]}\n`,
    { mode: 0o400 },
  );
  await mkdir(bundleDirectory, { recursive: true });
  await copyFile(bundlePath, path.join(bundleDirectory, bundleName));
  await chmod(path.join(bundleDirectory, bundleName), 0o500);
  assert.equal((await readFile(bundlePath)).length, Number(bundleSize));
  assert.equal(sha256(await readFile(bundlePath)), bundleSha);
  await mkdir(releaseDirectory, { recursive: true });
  await symlink(nodeDirectory, path.join(releaseDirectory, 'node'));
  await symlink(bundleDirectory, path.join(releaseDirectory, 'bundle'));
  const launcher = path.join(releaseDirectory, 'cafops');
  await writeFile(
    launcher,
    '#!/bin/sh\n' +
      'case "$0" in */*) cafops_release_parent=${0%/*} ;; *) cafops_release_parent=. ;; esac\n' +
      'cafops_release_directory=$(CDPATH= cd -- "$cafops_release_parent" && pwd -P) || exit 1\n' +
      'unset NODE_OPTIONS NODE_PATH\n' +
      'exec "$cafops_release_directory/node/bin/node" "$cafops_release_directory/bundle/cafops-bootstrap.mjs" "$@"\n',
    { mode: 0o500 },
  );
  await symlink(releaseDirectory, path.join(root, 'current'));
  return { platform, releaseDirectory };
}

try {
  const lockText = await readFile(lockPath, 'utf8');
  const lock = parseLock(lockText);
  assert.equal(lock.platforms.length, 4);
  assert.equal(lock.nodeVersion, '22.22.0');
  assert.equal(process.versions.node, lock.nodeVersion);

  const syntax = spawnSync('sh', ['-n', launcherPath], { encoding: 'utf8' });
  requireSuccess(syntax, 'stage-zero shell syntax check');
  assert.notEqual(
    (await lstat(launcherPath)).mode & 0o111,
    0,
    'the documented bootstrap launcher must be executable',
  );

  const planRoot = await makeTemporaryRoot('gamecarry-cafops-plan-root');
  await rm(planRoot, { recursive: true });
  const plan = runLauncher('plan', planRoot);
  requireSuccess(plan, 'read-only bootstrap plan');
  assert.match(plan.stdout, /Cafops stage-zero plan \(read-only\)/u);
  await assert.rejects(
    lstat(planRoot),
    'bootstrap plan created its install root',
  );

  const directPlanRoot = await makeTemporaryRoot(
    'gamecarry-cafops-direct-plan-root',
  );
  await rm(directPlanRoot, { recursive: true });
  requireSuccess(
    runLauncherDirect('plan', directPlanRoot),
    'documented direct bootstrap command',
  );
  await assert.rejects(
    lstat(directPlanRoot),
    'direct bootstrap plan created its install root',
  );

  const systemRoot = runLauncher('plan', '/etc/gamecarry-cafops');
  assert.notEqual(systemRoot.status, 0);
  assert.match(
    systemRoot.stderr,
    /must not contain aliases|unsafe bootstrap install root/u,
  );

  for (const aliasedSystemRoot of [
    '/tmp/../etc/cafops-review',
    '//etc/cafops-review',
  ]) {
    const result = runLauncher('plan', aliasedSystemRoot);
    assert.notEqual(result.status, 0);
    assert.match(
      result.stderr,
      /dot-component aliases|must not contain aliases|unsafe bootstrap install root/u,
    );
  }

  const dotAliasParent = await makeTemporaryRoot(
    'gamecarry-cafops-dot-alias-root',
  );
  const dotAliasRoot = `${dotAliasParent}/missing/../outside/install`;
  const dotAlias = runLauncher('plan', dotAliasRoot);
  assert.notEqual(dotAlias.status, 0);
  assert.match(dotAlias.stderr, /dot-component aliases/u);
  await assert.rejects(
    lstat(path.join(dotAliasParent, 'missing')),
    'dot-component validation created an intermediate directory',
  );

  const commandMarker = path.join(
    await makeTemporaryRoot('gamecarry-cafops-command-marker'),
    'executed',
  );
  const commandRoot = `/tmp/cafops-$(touch ${commandMarker})`;
  const commandSyntax = runLauncher('plan', commandRoot);
  assert.notEqual(commandSyntax.status, 0);
  assert.match(commandSyntax.stderr, /unsafe shell syntax/u);
  await assert.rejects(
    lstat(commandMarker),
    'install-root text was evaluated as shell code',
  );

  const linkedParent = await makeTemporaryRoot('gamecarry-cafops-linked-root');
  const linkedTarget = path.join(linkedParent, 'target');
  const linkedRoot = path.join(linkedParent, 'install-link');
  await mkdir(linkedTarget);
  await symlink(linkedTarget, linkedRoot);
  const linked = runLauncher('plan', linkedRoot);
  assert.notEqual(linked.status, 0);
  assert.match(linked.stderr, /must not be a symbolic link/u);

  const linkedManagedParent = await makeTemporaryRoot(
    'gamecarry-cafops-linked-managed-root',
  );
  const linkedManagedTarget = path.join(linkedManagedParent, 'outside');
  const linkedManagedRoot = path.join(linkedManagedParent, 'install');
  await mkdir(linkedManagedTarget);
  await mkdir(linkedManagedRoot);
  await symlink(linkedManagedTarget, path.join(linkedManagedRoot, 'versions'));
  const linkedManaged = runLauncher('plan', linkedManagedRoot);
  assert.notEqual(linkedManaged.status, 0);
  assert.match(linkedManaged.stderr, /managed bootstrap path/u);

  const missingRoot = await makeTemporaryRoot('gamecarry-cafops-missing-root');
  await rm(missingRoot, { recursive: true });
  const missing = runLauncher('verify', missingRoot);
  assert.notEqual(missing.status, 0);
  assert.match(missing.stderr, /absent or does not match the lock/u);
  await assert.rejects(lstat(missingRoot), 'bootstrap verify created state');

  const tamperedSource = await makeTemporaryRoot(
    'gamecarry-cafops-tampered-source',
  );
  await copyFile(
    launcherPath,
    path.join(tamperedSource, 'cafops-bootstrap.sh'),
  );
  await copyFile(lockPath, path.join(tamperedSource, 'bootstrap.lock'));
  await writeFile(
    path.join(tamperedSource, 'cafops-bootstrap.mjs'),
    `${await readFile(bundlePath, 'utf8')}\n// tampered\n`,
  );
  const tampered = runLauncher(
    'plan',
    path.join(tamperedSource, 'install'),
    path.join(tamperedSource, 'cafops-bootstrap.sh'),
  );
  assert.notEqual(tampered.status, 0);
  assert.match(tampered.stderr, /size verification failed/u);

  const malformedSource = await makeTemporaryRoot(
    'gamecarry-cafops-malformed-source',
  );
  await copyFile(
    launcherPath,
    path.join(malformedSource, 'cafops-bootstrap.sh'),
  );
  await copyFile(
    bundlePath,
    path.join(malformedSource, 'cafops-bootstrap.mjs'),
  );
  await writeFile(
    path.join(malformedSource, 'bootstrap.lock'),
    `${lockText}command\trm -rf /\n`,
  );
  const malformed = runLauncher(
    'plan',
    path.join(malformedSource, 'install'),
    path.join(malformedSource, 'cafops-bootstrap.sh'),
  );
  assert.notEqual(malformed.status, 0);
  assert.match(malformed.stderr, /invalid or incomplete schema/u);

  const failedApplyRoot = await makeTemporaryRoot(
    'gamecarry-cafops-failed-apply-root',
  );
  const failedApplyBin = await makeTemporaryRoot(
    'gamecarry-cafops-failed-apply-bin',
  );
  const failingCurl = path.join(failedApplyBin, 'curl');
  await writeFile(failingCurl, '#!/bin/sh\nexit 9\n');
  await chmod(failingCurl, 0o700);
  const failedApply = runLauncher('apply', failedApplyRoot, launcherPath, {
    PATH: `${failedApplyBin}:${process.env.PATH}`,
  });
  assert.notEqual(failedApply.status, 0);
  const failedCacheEntries = await readdir(path.join(failedApplyRoot, 'cache'));
  assert.deepEqual(
    failedCacheEntries.filter((name) => name.startsWith('attempt.')),
    [],
    'failed bootstrap retained a private attempt directory',
  );
  await assert.rejects(
    lstat(path.join(failedApplyRoot, '.apply.lock')),
    'failed bootstrap retained its writer lock',
  );

  const linkedLockRoot = await makeTemporaryRoot(
    'gamecarry-cafops-linked-lock-root',
  );
  const linkedLockOutside = await makeTemporaryRoot(
    'gamecarry-cafops-linked-lock-outside',
  );
  const linkedLockOwner = path.join(linkedLockOutside, 'owner-pid');
  await writeFile(linkedLockOwner, '999999999\n');
  await symlink(linkedLockOutside, path.join(linkedLockRoot, '.apply.lock'));
  const linkedLockApply = runLauncher('apply', linkedLockRoot);
  assert.notEqual(linkedLockApply.status, 0);
  assert.match(linkedLockApply.stderr, /lock must be one ordinary directory/u);
  assert.equal(await readFile(linkedLockOwner, 'utf8'), '999999999\n');

  const linkedOwnerRoot = await makeTemporaryRoot(
    'gamecarry-cafops-linked-owner-root',
  );
  const linkedOwnerOutside = await makeTemporaryRoot(
    'gamecarry-cafops-linked-owner-outside',
  );
  const linkedOwnerEvidence = path.join(linkedOwnerOutside, 'owner-pid');
  await writeFile(linkedOwnerEvidence, '999999999\n');
  const linkedOwnerLock = path.join(linkedOwnerRoot, '.apply.lock');
  await mkdir(linkedOwnerLock);
  await symlink(linkedOwnerEvidence, path.join(linkedOwnerLock, 'owner-pid'));
  const linkedOwnerApply = runLauncher('apply', linkedOwnerRoot);
  assert.notEqual(linkedOwnerApply.status, 0);
  assert.match(
    linkedOwnerApply.stderr,
    /owner evidence must not be a symbolic link/u,
  );
  assert.equal(await readFile(linkedOwnerEvidence, 'utf8'), '999999999\n');

  const convergedRoot = await makeTemporaryRoot(
    'gamecarry-cafops-converged-root',
  );
  const fixture = await buildConvergedFixture(convergedRoot, lock);
  const before = await inventory(convergedRoot);

  const preloadRoot = await makeTemporaryRoot(
    'gamecarry-cafops-preload-canary',
  );
  const preloadMarker = path.join(preloadRoot, 'executed');
  const preloadModule = path.join(preloadRoot, 'preload.cjs');
  await writeFile(
    preloadModule,
    `require('node:fs').writeFileSync(${JSON.stringify(preloadMarker)}, 'executed');\n`,
  );
  const preloadAttempt = spawnSync(
    path.join(fixture.releaseDirectory, 'cafops'),
    ['invalid'],
    {
      cwd: bootstrapRoot,
      encoding: 'utf8',
      env: {
        ...process.env,
        NODE_OPTIONS: `--require=${preloadModule}`,
        NODE_PATH: preloadRoot,
      },
    },
  );
  assert.notEqual(preloadAttempt.status, 0);
  await assert.rejects(
    lstat(preloadMarker),
    'the installed launcher allowed a Node preload before Cafops',
  );

  const applyLock = path.join(convergedRoot, '.apply.lock');
  await mkdir(applyLock);
  await writeFile(path.join(applyLock, 'owner-pid'), `${process.pid}\n`);
  const competingApply = runLauncher('apply', convergedRoot);
  assert.notEqual(competingApply.status, 0);
  assert.match(competingApply.stderr, /still owns this install root/u);
  await rm(applyLock, { recursive: true });

  await mkdir(applyLock);
  await writeFile(path.join(applyLock, 'owner-pid'), '999999999\n');
  const recoveredApply = runLauncher('apply', convergedRoot);
  requireSuccess(recoveredApply, 'stale bootstrap writer-lock recovery');
  await assert.rejects(lstat(applyLock), 'bootstrap apply lock was retained');

  const apply = runLauncher('apply', convergedRoot);
  requireSuccess(apply, 'already-converged bootstrap apply');
  const after = await inventory(convergedRoot);
  const omitEvidence = (entries) =>
    entries.filter(
      ({ child }) => child !== 'receipts' && !child.startsWith('receipts/'),
    );
  assert.deepEqual(
    omitEvidence(after),
    omitEvidence(before),
    'second apply changed managed tool state',
  );
  const receipt = JSON.parse(apply.stdout);
  assert.equal(receipt.schema, 'gamecarry.cafops-bootstrap-receipt@1');
  assert.equal(receipt.status, 'already-converged');
  assert.equal(receipt.nodeVersion, lock.nodeVersion);
  assert.equal(receipt.nodeExecutableSha256, `sha256:${fixture.platform[7]}`);
  assert.equal(receipt.platform, process.platform);
  assert.equal(receipt.architecture, process.arch);
  assert.equal(
    JSON.stringify(receipt).includes('cafops-secret-canary-must-not-escape'),
    false,
  );
  const cacheEntries = await readdir(path.join(convergedRoot, 'cache')).catch(
    (error) => {
      if (error?.code === 'ENOENT') return [];
      throw error;
    },
  );
  assert.deepEqual(
    cacheEntries.filter((name) => name.startsWith('attempt.')),
    [],
    'bootstrap retained a private attempt directory',
  );
  assert.equal(JSON.stringify(receipt).includes(convergedRoot), false);
  assert.equal(
    await readlink(path.join(convergedRoot, 'current')),
    fixture.releaseDirectory,
  );
  const verify = runLauncher('verify', convergedRoot);
  requireSuccess(verify, 'independent bootstrap verification');

  const switchRoot = await makeTemporaryRoot('gamecarry-cafops-switch-root');
  const switchFixture = await buildConvergedFixture(switchRoot, lock);
  const previousRelease = path.join(switchRoot, 'releases', 'previous');
  await mkdir(previousRelease);
  await unlink(path.join(switchRoot, 'current'));
  await symlink(previousRelease, path.join(switchRoot, 'current'));
  const switched = runLauncher('apply', switchRoot);
  requireSuccess(switched, 'atomic bootstrap release switch');
  assert.equal(JSON.parse(switched.stdout).status, 'bootstrap-installed');
  assert.equal(
    await readlink(path.join(switchRoot, 'current')),
    switchFixture.releaseDirectory,
  );
  assert.deepEqual(
    await readdir(previousRelease),
    [],
    'current-link replacement wrote its candidate through the previous link',
  );
  const switchedVerify = runLauncher('verify', switchRoot);
  requireSuccess(switchedVerify, 'post-switch bootstrap verification');

  const tamperedRuntimeRoot = await makeTemporaryRoot(
    'gamecarry-cafops-tampered-runtime',
  );
  const tamperedRuntimeFixture = await buildConvergedFixture(
    tamperedRuntimeRoot,
    lock,
  );
  const tamperedNode = path.join(
    tamperedRuntimeRoot,
    'versions',
    `node-v${lock.nodeVersion}-${process.platform}-${process.arch}`,
    'bin',
    'node',
  );
  await unlink(tamperedNode);
  await writeFile(tamperedNode, '#!/bin/sh\nprintf v22.22.0\\n\n', {
    mode: 0o500,
  });
  const tamperedRuntime = runLauncher('verify', tamperedRuntimeRoot);
  assert.notEqual(tamperedRuntime.status, 0);
  assert.match(tamperedRuntime.stderr, /absent or does not match the lock/u);
  assert.equal(
    await readlink(path.join(tamperedRuntimeRoot, 'current')),
    tamperedRuntimeFixture.releaseDirectory,
  );

  process.stdout.write(
    `Verified Cafops stage zero: ${lock.nodeVersion}; ${process.platform}/${process.arch}; bundle=sha256:${lock.bundle[3]}; second-apply=no-managed-change\n`,
  );
} finally {
  await Promise.all(
    temporaryRoots.map((root) => rm(root, { force: true, recursive: true })),
  );
}
