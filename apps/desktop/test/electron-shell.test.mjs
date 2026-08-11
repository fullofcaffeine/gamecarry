import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { mkdtemp, rm } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

import electronPath from 'electron';

const packageRoot = fileURLToPath(new URL('../', import.meta.url));
const marker = 'GAMECARRY_ELECTRON_SMOKE ';

test(
  'launches the real hardened Electron shell',
  { timeout: 30_000 },
  async () => {
    const userData = await mkdtemp(
      path.join(os.tmpdir(), 'gamecarry-electron-smoke-'),
    );
    try {
      const child = spawn(
        electronPath,
        [`--user-data-dir=${userData}`, packageRoot],
        {
          cwd: packageRoot,
          env: { ...process.env, GAMECARRY_ELECTRON_SMOKE: '1' },
          stdio: ['ignore', 'pipe', 'pipe'],
        },
      );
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

      const killTimer = setTimeout(() => child.kill('SIGKILL'), 20_000);
      const exit = await new Promise((resolve, reject) => {
        child.once('error', reject);
        child.once('exit', (code, signal) => resolve({ code, signal }));
      }).finally(() => clearTimeout(killTimer));

      assert.deepEqual(exit, { code: 0, signal: null }, stderr);
      const line = stdout
        .split(/\r?\n/u)
        .find((candidate) => candidate.startsWith(marker));
      assert.notEqual(line, undefined, `Missing smoke observation.\n${stderr}`);
      const observation = JSON.parse(line.slice(marker.length));

      assert.deepEqual(observation, {
        renderer: {
          heading: 'Minecraft Bedrock',
          processType: 'undefined',
          requireType: 'undefined',
          bridgeKeys: [
            'status',
            'inspectShell',
            'cancelOperation',
            'onOperationEvent',
          ],
          bridgeFrozen: true,
          status: {
            schemaVersion: 'gamecarry.desktop-shell-status@1',
            runtime: 'electron',
            authority: 'presentation-only',
            exposesPrivilegedCommands: false,
          },
          inspection: {
            formatVersion: 'gamecarry.desktop.inspect-response@1',
            requestId: 'smoke-inspect',
            operationId: 'desktop-inspect:smoke-inspect',
            outcome: 'inspected',
            status: {
              schemaVersion: 'gamecarry.desktop-shell-status@1',
              runtime: 'electron',
              authority: 'presentation-only',
              exposesPrivilegedCommands: false,
            },
            issue: null,
          },
          wrongVersionInspection: {
            formatVersion: 'gamecarry.desktop.inspect-response@1',
            requestId: null,
            operationId: null,
            outcome: 'rejected',
            status: null,
            issue: {
              code: 'version.major',
              path: '$.formatVersion',
              message: 'Expected gamecarry.desktop.inspect-request@1.',
            },
          },
          malformedInspection: {
            formatVersion: 'gamecarry.desktop.inspect-response@1',
            requestId: null,
            operationId: null,
            outcome: 'rejected',
            status: null,
            issue: {
              code: 'field.object',
              path: '$',
              message:
                'Expected a plain object with the exact supported fields.',
            },
          },
          cancellation: {
            formatVersion: 'gamecarry.desktop.cancel-response@1',
            requestId: 'smoke-cancel',
            operationId: 'desktop-inspect:smoke-inspect',
            disposition: 'not-active',
            issue: null,
          },
          events: [
            {
              formatVersion: 'gamecarry.desktop.operation-event@1',
              requestId: 'smoke-inspect',
              operationId: 'desktop-inspect:smoke-inspect',
              sequence: 1,
              phase: 'accepted',
            },
            {
              formatVersion: 'gamecarry.desktop.operation-event@1',
              requestId: 'smoke-inspect',
              operationId: 'desktop-inspect:smoke-inspect',
              sequence: 2,
              phase: 'completed',
            },
          ],
          newWindowDenied: true,
        },
        currentUrl: 'gamecarry-app://shell/index.html',
        windowCount: 1,
      });
    } finally {
      await rm(userData, { force: true, recursive: true });
    }
  },
);
