import { spawn } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const packageRoot = fileURLToPath(new URL('./', import.meta.url));
const executable = path.join(
  packageRoot,
  'dist',
  process.platform === 'win32'
    ? 'contained-tree-helper.exe'
    : 'contained-tree-helper',
);

const MAX_DIAGNOSTIC_BYTES = 4096;
const MAX_STDOUT_CHUNK_BYTES = 1024 * 1024;

/**
 * Starts the one executable owned by this package.
 *
 * The caller cannot select an executable, arguments, working directory, or
 * environment. The returned object does not expose the child process or PID.
 */
export function startContainedTreeHelper(onStdout, onClosed) {
  if (typeof onStdout !== 'function' || typeof onClosed !== 'function') {
    throw new TypeError('Contained tree helper callbacks are required.');
  }

  let closed = false;
  let diagnosticBytes = 0;
  const child = spawn(executable, [], {
    cwd: packageRoot,
    env: {},
    shell: false,
    stdio: ['pipe', 'pipe', 'pipe'],
  });

  function settle(reason) {
    if (closed) return;
    closed = true;
    try {
      onClosed(reason);
    } catch {
      // A consumer callback cannot reopen or change the native process result.
    }
  }

  child.stdout.on('data', (chunk) => {
    if (closed) return;
    if (chunk.length > MAX_STDOUT_CHUNK_BYTES) {
      child.kill();
      settle('outputFailed');
      return;
    }
    try {
      onStdout(Buffer.from(chunk));
    } catch {
      child.kill();
      settle('consumerFailed');
    }
  });
  child.stdout.once('error', () => {
    child.kill();
    settle('outputFailed');
  });
  child.stdin.once('error', () => {
    child.kill();
    settle('inputFailed');
  });
  child.stderr.on('data', (chunk) => {
    diagnosticBytes += chunk.length;
    if (diagnosticBytes > MAX_DIAGNOSTIC_BYTES) {
      child.kill();
      settle('diagnosticLimitExceeded');
    }
  });
  child.stderr.once('error', () => {
    child.kill();
    settle('diagnosticFailed');
  });
  child.once('error', () => settle('spawnFailed'));
  child.once('close', (code, signal) => {
    if (diagnosticBytes !== 0) settle('helperDiagnostic');
    else if (code === 0 && signal === null) settle('cleanExit');
    else settle('helperFailed');
  });

  return Object.freeze({
    write(bytes, callback) {
      if (!Buffer.isBuffer(bytes) || typeof callback !== 'function') {
        throw new TypeError(
          'Contained tree helper writes require a Buffer and callback.',
        );
      }
      if (closed || child.stdin.destroyed) {
        callback('closed');
        return;
      }
      child.stdin.write(bytes, (problem) => {
        callback(problem == null ? null : 'writeFailed');
      });
    },
    closeInput() {
      if (closed || child.stdin.destroyed) return false;
      child.stdin.end();
      return true;
    },
    terminate() {
      if (closed) return false;
      return child.kill();
    },
  });
}
