import { spawn } from 'node:child_process';

export const wait = (milliseconds) =>
  new Promise((resolve) => setTimeout(resolve, milliseconds));

/**
 * Stop only a group whose leader we still own. On macOS a short probe can
 * finish before Node delivers its exit, and SIGTERM can report EPERM in
 * that gap. Keep waiting for exit, with the same deadline for a live child.
 * Report a failed forced stop to the caller instead of throwing from a timer.
 */
export function stopGroup(child, graceMs, fail) {
  function send(signal) {
    if (!child.pid || child.exitCode !== null || child.signalCode !== null)
      return;
    try {
      process.kill(-child.pid, signal);
    } catch (error) {
      if (error.code === 'ESRCH') return;
      if (signal === 'SIGTERM' && error.code === 'EPERM') return;
      fail(error);
    }
  }

  send('SIGTERM');
  return setTimeout(() => send('SIGKILL'), graceMs);
}

/** Wait for the command to close, including on cancellation, before removing its files. */
export async function run(
  command,
  args,
  { capture = false, signal, timeout = 0, ...options } = {},
) {
  signal.throwIfAborted();
  const child = spawn(command, args, {
    ...options,
    detached: true,
    stdio: capture
      ? ['ignore', 'pipe', 'pipe']
      : ['ignore', 'inherit', 'inherit'],
  });
  const output = { stdout: '', stderr: '' };
  for (const stream of capture ? ['stdout', 'stderr'] : []) {
    child[stream].setEncoding('utf8');
    child[stream].on('data', (chunk) => {
      output[stream] += chunk;
    });
  }
  let escalation;
  let timer;
  let stop;
  try {
    const result = await new Promise((resolve, reject) => {
      child.once('error', reject);
      child.once('close', (code, reason) => resolve({ code, reason }));
      stop = () => {
        escalation ??= stopGroup(child, 5000, reject);
      };
      if (timeout) timer = setTimeout(stop, timeout);
      signal.addEventListener('abort', stop, { once: true });
    });
    signal.throwIfAborted();
    if (escalation) throw new Error(command + ' timed out');
    if (result.code !== 0)
      throw new Error(
        `${command} ${args.join(' ')} stopped with ${result.reason ?? `exit ${result.code}`}: ${output.stderr || output.stdout}`,
      );
    return output;
  } finally {
    clearTimeout(timer);
    clearTimeout(escalation);
    signal.removeEventListener('abort', stop);
  }
}
