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
          bridgeKeys: ['status'],
          bridgeFrozen: true,
          status: {
            schemaVersion: 'gamecarry.desktop-shell-status@1',
            runtime: 'electron',
            authority: 'presentation-only',
            exposesPrivilegedCommands: false,
          },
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
