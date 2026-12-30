import { spawn } from 'node:child_process';

export const wait = (milliseconds) =>
  new Promise((resolve) => setTimeout(resolve, milliseconds));

/** Only signal the private process group created for this live child. */
export function signalGroup(child, signal) {
  if (!child.pid || child.exitCode !== null || child.signalCode !== null)
    return;
  try {
    process.kill(-child.pid, signal);
  } catch (error) {
    if (error.code !== 'ESRCH') throw error;
  }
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
  function stop() {
    if (escalation) return;
    signalGroup(child, 'SIGTERM');
    escalation = setTimeout(() => signalGroup(child, 'SIGKILL'), 5000);
  }
  const timer = timeout ? setTimeout(stop, timeout) : undefined;
  signal.addEventListener('abort', stop, { once: true });
  try {
    const result = await new Promise((resolve, reject) => {
      child.once('error', reject);
      child.once('close', (code, reason) => resolve({ code, reason }));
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
