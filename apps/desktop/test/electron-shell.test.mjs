import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { mkdtemp, rm } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

import electronPath from 'electron';

const packageRoot = fileURLToPath(new URL('../', import.meta.url));
const smokeMarker = 'GAMECARRY_ELECTRON_SMOKE ';
const fixtureMarker = 'GAMECARRY_DESKTOP_FIXTURE ';
const digestPattern = /^sha256:[0-9a-f]{64}$/u;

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

async function prepareFixture(root) {
  const result = await run(
    process.execPath,
    [path.join(packageRoot, 'dist-electron/prepare-worker-fixture.cjs'), root],
    {
      cwd: path.resolve(packageRoot, '../../packages/platform-node'),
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

async function runScenario(root, objectId, scenario) {
  const userData = await mkdtemp(
    path.join(os.tmpdir(), `gamecarry-electron-${scenario}-`),
  );
  try {
    const result = await run(
      electronPath,
      [`--user-data-dir=${userData}`, packageRoot],
      {
        cwd: packageRoot,
        env: {
          ...process.env,
          GAMECARRY_ELECTRON_SMOKE: '1',
          GAMECARRY_ELECTRON_SMOKE_SCENARIO: scenario,
          GAMECARRY_DESKTOP_SOURCE_ROOT: root,
          GAMECARRY_DESKTOP_SOURCE_ID: 'smoke-source',
          GAMECARRY_DESKTOP_SOURCE_OBJECT_ID: objectId,
        },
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
      .find((candidate) => candidate.startsWith(smokeMarker));
    assert.notEqual(
      line,
      undefined,
      `Missing smoke observation.\n${result.stderr}`,
    );
    return JSON.parse(line.slice(smokeMarker.length));
  } finally {
    await rm(userData, { force: true, recursive: true });
  }
}

function assertCommon(observation, root, objectId) {
  assert.equal(
    observation.renderer.heading,
    'Verify a backup before you trust it.',
  );
  assert.equal(observation.renderer.processType, 'undefined');
  assert.equal(observation.renderer.requireType, 'undefined');
  assert.deepEqual(observation.renderer.bridgeKeys, [
    'status',
    'verifyBundle',
    'cancelOperation',
    'onOperationEvent',
  ]);
  assert.equal(observation.renderer.bridgeFrozen, true);
  assert.deepEqual(observation.renderer.status, {
    schemaVersion: 'gamecarry.desktop-shell-status@1',
    runtime: 'electron',
    authority: 'bounded-worker-operations',
    exposesPrivilegedCommands: true,
    sourceId: 'smoke-source',
  });
  assert.equal(observation.renderer.newWindowDenied, true);
  assert.equal(observation.currentUrl, 'gamecarry-app://shell/index.html');
  assert.equal(observation.windowCount, 1);
  assert.equal(
    observation.renderer.wrongVersionVerification.issue.code,
    'version.major',
  );
  assert.equal(
    observation.renderer.malformedVerification.issue.code,
    'field.object',
  );
  assert.ok(observation.renderer.events.length >= 2);
  for (const [index, envelope] of observation.renderer.events.entries()) {
    assert.equal(envelope.requestId, `smoke-${observation.scenario}`);
    assert.equal(envelope.event.sequence, index + 1);
  }
  assert.equal(observation.renderer.events[0].event.phase, 'started');
  assert.equal(observation.renderer.events.at(-1).event.phase, 'terminal');
  const publicText = JSON.stringify(observation);
  assert.equal(publicText.includes(root), false);
  assert.equal(publicText.includes(objectId), false);
  assert.equal(publicText.includes('archiveBytes'), false);
}

test(
  'runs and cancels the real verifier in an Electron utility process',
  { timeout: 100_000 },
  async () => {
    const root = await mkdtemp(
      path.join(os.tmpdir(), 'gamecarry-desktop-worker-'),
    );
    try {
      const fixture = await prepareFixture(root);
      const valid = await runScenario(root, fixture.validObjectId, 'valid');
      assertCommon(valid, root, fixture.validObjectId);
      assert.equal(valid.renderer.verification.outcome, 'completed');
      assert.equal(valid.renderer.verification.bundleOutcome, 'verified');
      assert.match(
        valid.renderer.verification.operationReceipt.receiptDigest,
        digestPattern,
      );
      assert.match(
        valid.renderer.verification.verificationReceipt.receiptDigest,
        digestPattern,
      );
      assert.equal(valid.renderer.verification.problemCode, null);
      assert.equal(valid.renderer.cancellation, null);

      const cancelled = await runScenario(
        root,
        fixture.largeObjectId,
        'cancel',
      );
      assertCommon(cancelled, root, fixture.largeObjectId);
      assert.equal(cancelled.renderer.verification.outcome, 'cancelled');
      assert.equal(
        cancelled.renderer.verification.problemCode,
        'bundle.verification.cancelled',
      );
      assert.equal(cancelled.renderer.verification.verificationReceipt, null);
      assert.equal(cancelled.renderer.cancellation.disposition, 'accepted');
      assert.equal(
        cancelled.renderer.cancellation.operationId,
        cancelled.renderer.verification.operationId,
      );
    } finally {
      await rm(root, { force: true, recursive: true });
    }
  },
);
