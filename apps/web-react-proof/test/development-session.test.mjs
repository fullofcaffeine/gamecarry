import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { cp, mkdir, readFile, rm, writeFile } from 'node:fs/promises';
import path from 'node:path';
import readline from 'node:readline';
import { EventEmitter } from 'node:events';
import { PassThrough } from 'node:stream';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { chromium } from '@playwright/test';

const appRoot = path.resolve(
  path.dirname(fileURLToPath(import.meta.url)),
  '..',
);
const projectRoot = path.resolve(appRoot, '../..');
const DEVELOPMENT_SESSION_TIMEOUT_MS = 600_000;

function generatedPrefix(scope) {
  return `apps/web-react-proof/.genes/renderer/${scope}/generated`;
}

function eventStream(child) {
  const seen = [];
  const waiting = [];
  let terminalError;
  const lines = readline.createInterface({ input: child.stdout });
  lines.on('line', (line) => {
    let value;
    try {
      value = JSON.parse(line);
    } catch {
      return;
    }
    seen.push(value);
    for (let index = waiting.length - 1; index >= 0; index -= 1) {
      if (!waiting[index].predicate(value)) continue;
      const [{ resolve }] = waiting.splice(index, 1);
      resolve(value);
    }
  });
  // `exit` can precede delivery of the child's final stdout bytes. Terminalize
  // only after `close`, when readline has received every structured event.
  child.once('close', (code, signal) => {
    terminalError = new Error(
      `development command stopped before the expected event (${signal ?? `exit ${code}`})`,
    );
    for (const waiter of waiting.splice(0)) waiter.reject(terminalError);
  });
  return {
    wait(predicate) {
      const existing = seen.find(predicate);
      if (existing !== undefined) return Promise.resolve(existing);
      if (terminalError !== undefined) return Promise.reject(terminalError);
      return new Promise((resolve, reject) =>
        waiting.push({ predicate, resolve, reject }),
      );
    },
  };
}

test('settles event waits after the development command exits', async () => {
  const child = new EventEmitter();
  child.stdout = new PassThrough();
  const events = eventStream(child);
  const pendingRejection = assert.rejects(
    events.wait((record) => record.event?.kind === 'never-emitted'),
    /development command stopped before the expected event \(exit 0\)/,
  );

  child.emit('exit', 0, null);
  child.stdout.end(`${JSON.stringify({ event: { kind: 'observed' } })}\n`);
  const observed = await events.wait(
    (record) => record.event?.kind === 'observed',
  );
  child.emit('close', 0, null);

  assert.deepEqual(
    await events.wait((record) => record.event?.kind === 'observed'),
    observed,
  );
  await pendingRejection;
  await assert.rejects(
    events.wait((record) => record.event?.kind === 'never-emitted'),
    /development command stopped before the expected event \(exit 0\)/,
  );
});

test(
  'keeps the accepted browser generation through an invalid Haxe edit',
  // This one test performs three real Haxe compiler passes plus browser startup.
  // A busy development host can stretch those background-priority passes to
  // several minutes, so keep one finite bound around the complete scenario.
  { timeout: DEVELOPMENT_SESSION_TIMEOUT_MS },
  async () => {
    const scope = `test-${process.pid}`;
    const scopeRoot = path.join(appRoot, `.genes/renderer/${scope}`);
    const sourceRoot = path.join(scopeRoot, 'source');
    await mkdir(scopeRoot, { recursive: true });
    await cp(path.join(appRoot, 'src'), sourceRoot, { recursive: true });

    const child = spawn(process.execPath, ['tools/dev.mjs', '--json'], {
      cwd: appRoot,
      env: {
        ...process.env,
        GAMECARRY_DEV_PORT: '0',
        GAMECARRY_DEV_SCOPE: scope,
        GAMECARRY_RENDERER_SOURCE: sourceRoot,
      },
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    let stderr = '';
    child.stderr.setEncoding('utf8');
    child.stderr.on('data', (value) => (stderr += value));
    const events = eventStream(child);
    const exited = new Promise((resolve, reject) => {
      child.once('error', reject);
      child.once('exit', (code, signal) => resolve({ code, signal }));
    });
    let browser;

    try {
      const first = await events.wait(
        (record) => record.event?.kind === 'generation-accepted',
      );
      const ready = await events.wait(
        (record) => record.event?.kind === 'vite-ready',
      );
      const url = ready.event.urls[0];
      assert.equal(typeof url, 'string');

      browser = await chromium.launch();
      const page = await browser.newPage();
      await page.goto(url);
      await page.getByText('Local-first archive', { exact: true }).waitFor();

      const componentPath = path.join(
        sourceRoot,
        'gamecarry/reactproof/WorldArchive.hx',
      );
      const original = await readFile(componentPath, 'utf8');
      const invalid = original.replace(
        '  final passState = useState(1);',
        '  this is an intentional invalid edit;\n  final passState = useState(1);',
      );
      assert.notEqual(invalid, original);
      await writeFile(componentPath, invalid);
      const failure = await events.wait(
        (record) =>
          record.event?.kind === 'failed' &&
          record.event.failure.revision > first.event.accepted.revision,
      );
      assert.equal(failure.event.failure.retained.generation, 1);
      await page.getByText('Local-first archive', { exact: true }).waitFor();

      const refreshed = original.replace(
        '"Local-first archive"',
        '"Local-first archive refreshed"',
      );
      assert.notEqual(refreshed, original);
      await writeFile(componentPath, refreshed);
      const repaired = await events.wait(
        (record) =>
          record.event?.kind === 'generation-accepted' &&
          record.event.accepted.generation > first.event.accepted.generation,
      );
      assert.deepEqual(repaired.event.accepted.files.created, []);
      assert.deepEqual(repaired.event.accepted.files.deleted, []);
      assert.deepEqual(repaired.event.accepted.files.updated, [
        `${generatedPrefix(scope)}/gamecarry/reactproof/WorldArchive.tsx`,
      ]);
      await page
        .getByText('Local-first archive refreshed', { exact: true })
        .waitFor();
    } finally {
      await browser?.close();
      child.kill('SIGTERM');
      await events.wait((record) => record.event?.kind === 'closed');
      const result = await exited;
      await rm(scopeRoot, { recursive: true, force: true });
      assert.deepEqual(result, { code: 0, signal: null }, stderr);
    }
  },
);
