import assert from 'node:assert/strict';
import {
  lstat,
  mkdtemp,
  mkdir,
  readFile,
  rm,
  symlink,
  writeFile,
} from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import test from 'node:test';

import {
  acquireDirectoryLock,
  runCheckedCommand,
  withDirectoryLock,
} from './determinism-support.mjs';

test('a second lock owner cannot reach destructive work', async () => {
  const root = await mkdtemp(
    path.join(tmpdir(), 'gamecarry-determinism-lock-'),
  );
  const lock = path.join(root, 'control', 'determinism.lock');
  const sentinel = path.join(root, 'generated-sentinel');
  await writeFile(sentinel, 'preserve');
  const release = await acquireDirectoryLock(lock);
  try {
    await assert.rejects(
      withDirectoryLock(lock, async () => writeFile(sentinel, 'changed')),
      /Determinism check \d+ has held/,
    );
    assert.equal(await readFile(sentinel, 'utf8'), 'preserve');
  } finally {
    await release();
    await rm(root, { recursive: true, force: true });
  }
});

test('normal completion and task failure both release the lock', async () => {
  const root = await mkdtemp(
    path.join(tmpdir(), 'gamecarry-determinism-release-'),
  );
  const lock = path.join(root, 'control', 'determinism.lock');
  try {
    assert.equal(await withDirectoryLock(lock, async () => 'done'), 'done');
    await assert.rejects(
      withDirectoryLock(lock, async () => {
        throw new Error('injected task failure');
      }),
      /injected task failure/,
    );
    assert.equal(await withDirectoryLock(lock, async () => 'ready'), 'ready');
  } finally {
    await rm(root, { recursive: true, force: true });
  }
});

test('a malformed existing lock fails closed', async () => {
  const root = await mkdtemp(
    path.join(tmpdir(), 'gamecarry-determinism-stale-'),
  );
  const lock = path.join(root, 'control', 'determinism.lock');
  await mkdir(path.dirname(lock), { mode: 0o700 });
  await mkdir(lock, { mode: 0o700 });
  await writeFile(path.join(lock, 'owner.json'), '{not-json}\n');
  try {
    await assert.rejects(
      acquireDirectoryLock(lock),
      /Malformed determinism lock exists/,
    );
    assert.equal(
      await readFile(path.join(lock, 'owner.json'), 'utf8'),
      '{not-json}\n',
    );
  } finally {
    await rm(root, { recursive: true, force: true });
  }
});

test('release does not erase a lock whose ownership changed', async () => {
  const root = await mkdtemp(
    path.join(tmpdir(), 'gamecarry-determinism-owner-'),
  );
  const lock = path.join(root, 'control', 'determinism.lock');
  const release = await acquireDirectoryLock(lock);
  const ownerFile = path.join(lock, 'owner.json');
  const replacement = '{"pid":1,"startedAt":"2026-01-01T00:00:00.000Z"}\n';
  await writeFile(ownerFile, replacement);
  try {
    await assert.rejects(release(), /lock ownership changed/);
    assert.equal(await readFile(ownerFile, 'utf8'), replacement);
  } finally {
    await rm(root, { recursive: true, force: true });
  }
});

test('task and cleanup failures are both reported', async () => {
  const root = await mkdtemp(
    path.join(tmpdir(), 'gamecarry-determinism-double-failure-'),
  );
  const lock = path.join(root, 'control', 'determinism.lock');
  try {
    await assert.rejects(
      withDirectoryLock(lock, async () => {
        await writeFile(
          path.join(lock, 'owner.json'),
          '{"pid":1,"startedAt":"2026-01-01T00:00:00.000Z"}\n',
        );
        throw new Error('injected task failure');
      }),
      (problem) => {
        assert(problem instanceof AggregateError);
        assert.match(problem.message, /task and its lock cleanup both failed/);
        assert.match(problem.errors[0].message, /injected task failure/);
        assert.match(problem.errors[1].message, /lock ownership changed/);
        return true;
      },
    );
  } finally {
    await rm(root, { recursive: true, force: true });
  }
});

test(
  'a symlinked control directory fails before lock creation',
  { skip: process.platform === 'win32' },
  async () => {
    const root = await mkdtemp(
      path.join(tmpdir(), 'gamecarry-determinism-control-'),
    );
    const target = path.join(root, 'target');
    const control = path.join(root, 'control');
    await mkdir(target);
    await symlink(target, control);
    try {
      await assert.rejects(
        acquireDirectoryLock(path.join(control, 'determinism.lock')),
        /control directory is not private and owner-controlled/,
      );
      await assert.rejects(lstat(path.join(target, 'determinism.lock')));
    } finally {
      await rm(root, { recursive: true, force: true });
    }
  },
);

test('child command errors keep bounded process evidence', () => {
  assert.throws(
    () =>
      runCheckedCommand({
        command: path.join(tmpdir(), 'missing-gamecarry-command'),
        args: [],
        cwd: tmpdir(),
        label: 'missing command fixture',
      }),
    /missing command fixture failed[\s\S]*Spawn error: ENOENT/,
  );

  assert.throws(
    () =>
      runCheckedCommand({
        command: process.execPath,
        args: [
          '-e',
          'process.stdout.write("visible stdout\\n"); process.stderr.write("visible stderr\\n"); process.exit(7);',
        ],
        cwd: tmpdir(),
        label: 'nonzero fixture',
      }),
    /nonzero fixture failed[\s\S]*Exit status: 7[\s\S]*visible stdout[\s\S]*visible stderr/,
  );

  assert.throws(
    () =>
      runCheckedCommand({
        command: process.execPath,
        args: ['-e', 'process.stdout.write("x".repeat(8192));'],
        cwd: tmpdir(),
        label: 'overflow fixture',
        maxBuffer: 64,
      }),
    /overflow fixture failed[\s\S]*Spawn error: ENOBUFS/,
  );
});

test(
  'signal termination names the signal',
  { skip: process.platform === 'win32' },
  () => {
    assert.throws(
      () =>
        runCheckedCommand({
          command: process.execPath,
          args: ['-e', 'process.kill(process.pid, "SIGTERM");'],
          cwd: tmpdir(),
          label: 'signal fixture',
        }),
      /signal fixture failed[\s\S]*Signal: SIGTERM/,
    );
  },
);
