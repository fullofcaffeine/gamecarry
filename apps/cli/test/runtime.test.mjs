import assert from 'node:assert/strict';
import { execFile } from 'node:child_process';
import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { promisify } from 'node:util';
import test from 'node:test';

import { DoctorService } from '../dist/gamecarry/cli/doctor/DoctorService.js';

const execFileAsync = promisify(execFile);
const entrypoint = fileURLToPath(
  new URL('../dist/gamecarry.cjs', import.meta.url),
);
const toolchain = JSON.parse(
  await readFile(
    new URL('../../../config/toolchain.json', import.meta.url),
    'utf8',
  ),
);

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

test('operation-event consumes the shared canonical event contract', async () => {
  const event = {
    formatVersion: 'gamecarry.operation-event@1',
    operationId: 'verify-operation-1',
    sequence: 2,
    phase: 'hashing',
    itemId: 'entry-abc123',
    completedBytes: '4096',
    totalBytes: null,
    terminal: null,
  };
  const jsonRun = await execFileAsync(
    process.execPath,
    [entrypoint, 'operationEvent', JSON.stringify(event), '--json'],
    { encoding: 'utf8' },
  );
  const humanRun = await execFileAsync(
    process.execPath,
    [entrypoint, 'operationEvent', JSON.stringify(event)],
    { encoding: 'utf8' },
  );

  assert.deepEqual(JSON.parse(jsonRun.stdout), event);
  assert.equal(
    humanRun.stdout,
    'verify-operation-1 #2 hashing item=entry-abc123 bytes=4096\n',
  );

  await assert.rejects(
    execFileAsync(
      process.execPath,
      [entrypoint, 'operationEvent', '{"phase":"completed"}', '--json'],
      { encoding: 'utf8' },
    ),
    (error) => {
      assert.equal(error.code, 2);
      assert.deepEqual(JSON.parse(error.stdout), {
        code: 'operation.event.invalid',
        message: 'The operation event is invalid.',
      });
      return true;
    },
  );
});

test('doctor --json reports one stable typed result without reading game data', async () => {
  const first = await execFileAsync(
    process.execPath,
    [entrypoint, 'doctor', '--json'],
    { encoding: 'utf8' },
  );
  const second = await execFileAsync(
    process.execPath,
    [entrypoint, 'doctor', '--json'],
    { encoding: 'utf8' },
  );

  assert.equal(first.stderr, '');
  assert.equal(second.stderr, '');
  assert.equal(first.stdout, second.stdout);

  const report = JSON.parse(first.stdout);
  assert.deepEqual(Object.keys(report), [
    'schemaVersion',
    'status',
    'exitCode',
    'product',
    'version',
    'toolchain',
    'platform',
    'capabilities',
    'providers',
    'diagnostics',
  ]);
  assert.equal(report.schemaVersion, 'gamecarry.doctor@1');
  assert.equal(report.status, 'healthy');
  assert.equal(report.exitCode, 0);
  assert.equal(report.toolchain.runtimeNode, process.versions.node);
  assert.deepEqual(report.toolchain.build, {
    node: toolchain.node,
    pnpm: toolchain.pnpm,
    haxe: toolchain.haxe,
    lix: toolchain.lix,
    typescript: toolchain.typescript,
    genes: {
      version: toolchain.genes.version,
      revision: toolchain.genes.revision,
    },
    tinkCli: {
      version: toolchain.tinkCli.version,
      revision: toolchain.tinkCli.revision,
    },
  });
  assert.equal(report.capabilities.writableTemp, true);
  assert.deepEqual(report.providers, []);
  assert.deepEqual(report.diagnostics, []);
});

test('human doctor output is derived from the same report fields', async () => {
  const jsonRun = await execFileAsync(
    process.execPath,
    [entrypoint, 'doctor', '--json'],
    { encoding: 'utf8' },
  );
  const humanRun = await execFileAsync(
    process.execPath,
    [entrypoint, 'doctor'],
    {
      encoding: 'utf8',
    },
  );
  const report = JSON.parse(jsonRun.stdout);

  assert.equal(humanRun.stderr, '');
  assert.equal(
    humanRun.stdout,
    [
      `GameCarry doctor: ${report.status}`,
      `Version: ${report.version}`,
      `Runtime: Node ${report.toolchain.runtimeNode}`,
      `Platform: ${report.platform.name}/${report.platform.architecture} (supported)`,
      'Writable temporary space: yes',
      'Providers: none in this build',
      `Build pins: Haxe ${report.toolchain.build.haxe}, Genes ${report.toolchain.build.genes.version} (${report.toolchain.build.genes.revision})`,
      '',
    ].join('\n'),
  );
});

test('doctor result states have stable exit codes', () => {
  const base = {
    nodeVersion: toolchain.node,
    platform: 'linux',
    architecture: 'x64',
    platformSupported: true,
    writableTemp: true,
    providers: [],
    diagnostics: [],
  };

  const healthy = DoctorService.evaluate({ inspect: () => base });
  assert.equal(healthy.status, 'healthy');
  assert.equal(healthy.exitCode, 0);

  const degraded = DoctorService.evaluate({
    inspect: () => ({
      ...base,
      diagnostics: [
        {
          code: 'doctor.optional.unavailable',
          severity: 'warning',
          message: 'An optional capability is unavailable.',
        },
      ],
    }),
  });
  assert.equal(degraded.status, 'degraded');
  assert.equal(degraded.exitCode, 10);

  const unsupported = DoctorService.evaluate({
    inspect: () => ({ ...base, writableTemp: false }),
  });
  assert.equal(unsupported.status, 'unsupported');
  assert.equal(unsupported.exitCode, 20);

  const diagnosticError = DoctorService.evaluate({
    inspect: () => ({
      ...base,
      diagnostics: [
        {
          code: 'doctor.required.failed',
          severity: 'error',
          message: 'A required capability failed.',
        },
      ],
    }),
  });
  assert.equal(diagnosticError.status, 'unsupported');
  assert.equal(diagnosticError.exitCode, 20);

  const internal = DoctorService.evaluate({
    inspect: () => {
      throw new Error('private host detail');
    },
  });
  assert.equal(internal.status, 'internalFailure');
  assert.equal(internal.exitCode, 70);
  assert.equal(JSON.stringify(internal).includes('private host detail'), false);
});

test('provider reporting is sorted and unavailable providers degrade the result', () => {
  const report = DoctorService.evaluate({
    inspect: () => ({
      nodeVersion: toolchain.node,
      platform: 'linux',
      architecture: 'x64',
      platformSupported: true,
      writableTemp: true,
      providers: [
        { id: 'z-provider', available: true },
        { id: 'a-provider', available: false },
      ],
      diagnostics: [],
    }),
  });

  assert.deepEqual(
    report.providers.map((provider) => provider.id),
    ['a-provider', 'z-provider'],
  );
  assert.equal(report.status, 'degraded');
  assert.equal(report.exitCode, 10);
  assert.equal(report.diagnostics[0]?.code, 'doctor.provider.unavailable');
});

test('a runtime Node mismatch is degraded rather than silently healthy', () => {
  const report = DoctorService.evaluate({
    inspect: () => ({
      nodeVersion: '0.0.0-test',
      platform: 'linux',
      architecture: 'x64',
      platformSupported: true,
      writableTemp: true,
      providers: [],
      diagnostics: [],
    }),
  });

  assert.equal(report.status, 'degraded');
  assert.equal(report.exitCode, 10);
  assert.equal(report.diagnostics[0]?.code, 'doctor.node.versionMismatch');
});
