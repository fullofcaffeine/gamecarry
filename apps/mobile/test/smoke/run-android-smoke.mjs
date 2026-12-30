import { fork } from 'node:child_process';

// Keep the owner of the temporary device alive long enough to clean up even
// if this entry point is killed. Unexpected loss of IPC cancels the same run.
const owner = fork(new URL('./android-smoke.mjs', import.meta.url), [], {
  stdio: ['ignore', 'inherit', 'inherit', 'ipc'],
});
for (const signal of ['SIGHUP', 'SIGINT', 'SIGTERM'])
  process.on(signal, () => owner.kill(signal));
owner.once('exit', (code) => {
  process.exitCode = code ?? 1;
});
