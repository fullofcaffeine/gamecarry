import { randomUUID } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { lstat, mkdir, readFile, rm, writeFile } from 'node:fs/promises';
import path from 'node:path';

const ownerFileName = 'owner.json';
const maximumOwnerBytes = 4096;
const maximumDiagnosticBytes = 16 * 1024;
const commandOutputLimit = 16 * 1024 * 1024;

/**
 * Runs one destructive task while it owns an atomic directory lock.
 *
 * The lock protects one worktree. If the process stops before cleanup, the
 * remaining lock blocks another task from deleting output during recovery.
 */
export async function withDirectoryLock(lockDirectory, task) {
  const release = await acquireDirectoryLock(lockDirectory);
  const noTaskProblem = Symbol('no task problem');
  let taskProblem = noTaskProblem;
  try {
    return await task();
  } catch (problem) {
    taskProblem = problem;
    throw problem;
  } finally {
    try {
      await release();
    } catch (releaseProblem) {
      if (taskProblem !== noTaskProblem) {
        throw new AggregateError(
          [taskProblem, releaseProblem],
          'The determinism task and its lock cleanup both failed.',
        );
      }
      throw releaseProblem;
    }
  }
}

/** Acquires one lock and returns an ownership-checked release function. */
export async function acquireDirectoryLock(lockDirectory) {
  const controlDirectory = path.dirname(lockDirectory);
  await mkdir(controlDirectory, { recursive: true, mode: 0o700 });
  const controlStatus = await lstat(controlDirectory);
  if (
    !controlStatus.isDirectory() ||
    controlStatus.isSymbolicLink() ||
    (process.platform !== 'win32' && (controlStatus.mode & 0o077) !== 0) ||
    (process.getuid !== undefined && controlStatus.uid !== process.getuid())
  ) {
    throw new Error(
      `The determinism control directory is not private and owner-controlled: ${controlDirectory}`,
    );
  }

  try {
    await mkdir(lockDirectory, { mode: 0o700 });
  } catch (problem) {
    if (errorCode(problem) !== 'EEXIST') throw problem;
    throw new Error(await describeExistingLock(lockDirectory));
  }

  const owner = Object.freeze({
    nonce: randomUUID(),
    pid: process.pid,
    startedAt: new Date().toISOString(),
  });
  const ownerBytes = `${JSON.stringify(owner)}\n`;
  const ownerFile = path.join(lockDirectory, ownerFileName);

  try {
    await writeFile(ownerFile, ownerBytes, {
      encoding: 'utf8',
      flag: 'wx',
      mode: 0o600,
    });
  } catch (problem) {
    await rm(lockDirectory, { recursive: true, force: true });
    throw problem;
  }

  let released = false;
  return async function releaseDirectoryLock() {
    if (released) return;
    const currentOwner = await readBoundedOwnerFile(ownerFile);
    if (currentOwner !== ownerBytes) {
      throw new Error(
        `Determinism lock ownership changed at ${lockDirectory}. ` +
          'The checker left the lock in place to protect another process.',
      );
    }
    await rm(lockDirectory, { recursive: true, force: false });
    released = true;
  };
}

/** Runs a child command and reports its exact process-level failure. */
export function runCheckedCommand({
  args,
  command,
  cwd,
  label,
  maxBuffer = commandOutputLimit,
}) {
  const result = spawnSync(command, args, {
    cwd,
    encoding: 'utf8',
    maxBuffer,
    stdio: ['ignore', 'pipe', 'pipe'],
  });

  if (
    result.error === undefined &&
    result.signal === null &&
    result.status === 0
  ) {
    return;
  }

  const details = [`Command: ${label}`];
  if (result.error !== undefined) {
    const code = errorCode(result.error);
    details.push(
      `Spawn error: ${code === null ? result.error.message : `${code}: ${result.error.message}`}`,
    );
  }
  if (result.signal !== null) details.push(`Signal: ${result.signal}`);
  if (result.status !== null) details.push(`Exit status: ${result.status}`);
  appendDiagnostic(details, 'Standard output', result.stdout);
  appendDiagnostic(details, 'Standard error', result.stderr);
  throw new Error(`${label} failed.\n${details.join('\n')}`);
}

async function describeExistingLock(lockDirectory) {
  const recovery =
    'Wait for the active checker and its child builds to stop. ' +
    'Remove the lock only after you verify that no checker or child build remains.';
  try {
    const status = await lstat(lockDirectory);
    if (!status.isDirectory() || status.isSymbolicLink()) {
      return `Unsafe determinism lock path exists at ${lockDirectory}. ${recovery}`;
    }
    const owner = parseOwner(
      await readBoundedOwnerFile(path.join(lockDirectory, ownerFileName)),
    );
    if (owner === null) {
      return `Malformed determinism lock exists at ${lockDirectory}. ${recovery}`;
    }
    return (
      `Determinism check ${owner.pid} has held ${lockDirectory} since ${owner.startedAt}. ` +
      recovery
    );
  } catch {
    return `Unreadable determinism lock exists at ${lockDirectory}. ${recovery}`;
  }
}

async function readBoundedOwnerFile(ownerFile) {
  const status = await lstat(ownerFile);
  if (
    !status.isFile() ||
    status.isSymbolicLink() ||
    status.size > maximumOwnerBytes
  ) {
    throw new Error(
      'The determinism lock owner file is not a bounded regular file.',
    );
  }
  return readFile(ownerFile, 'utf8');
}

function parseOwner(source) {
  try {
    const value = JSON.parse(source);
    if (
      typeof value !== 'object' ||
      value === null ||
      Array.isArray(value) ||
      !Number.isSafeInteger(value.pid) ||
      value.pid <= 0 ||
      typeof value.startedAt !== 'string' ||
      Number.isNaN(Date.parse(value.startedAt))
    ) {
      return null;
    }
    return Object.freeze({ pid: value.pid, startedAt: value.startedAt });
  } catch {
    return null;
  }
}

function appendDiagnostic(details, name, source) {
  if (typeof source !== 'string' || source.length === 0) return;
  const truncated = source.length > maximumDiagnosticBytes;
  const text = truncated ? source.slice(-maximumDiagnosticBytes) : source;
  details.push(
    `${name}${truncated ? ' (last 16384 characters)' : ''}:\n${text}`,
  );
}

function errorCode(problem) {
  if (typeof problem !== 'object' || problem === null || !('code' in problem)) {
    return null;
  }
  return typeof problem.code === 'string' ? problem.code : null;
}
