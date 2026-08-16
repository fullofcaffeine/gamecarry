import { performance } from 'node:perf_hooks';

import {
  appRouter,
  proofHandlers,
  proofPermissionPolicy,
} from '../dist/runtime/app-router.js';
import { createHandwrittenProductRouter } from '../dist/test/handwritten-product-router.js';
import { AuthenticationState } from '../dist/ts-gen/gamecarry/auth/AuthenticationState.js';
import { Principal } from '../dist/ts-gen/gamecarry/auth/Principal.js';

if (typeof globalThis.gc !== 'function') {
  throw new Error('performance worker requires --expose-gc');
}

const mode = process.argv[2];
if (mode !== 'generated' && mode !== 'handwritten') {
  throw new Error('performance worker requires generated or handwritten mode');
}

const handwritten = createHandwrittenProductRouter(proofHandlers, {
  permissionPolicy: proofPermissionPolicy,
  reportFailure: () => undefined,
});
const router = mode === 'generated' ? appRouter : handwritten;
const caller = router.createCaller({
  requestId: `performance-${mode}`,
  authentication: AuthenticationState.Authenticated(
    new Principal('account-proof', {
      sessionId: 'session-performance',
      authenticatedAtMs: 1,
      expiresAtMs: 2,
      methods: [],
    }),
  ),
});
const input = { cursor: null, limit: 25 };

for (let index = 0; index < 1_000; index += 1) {
  await caller.archive.catalog(input);
}

globalThis.gc();
const heapBefore = process.memoryUsage().heapUsed;
const durations = [];
for (let index = 0; index < 10_000; index += 1) {
  const started = performance.now();
  await caller.archive.catalog(input);
  durations.push(performance.now() - started);
}
globalThis.gc();
const heapAfter = process.memoryUsage().heapUsed;
durations.sort((left, right) => left - right);
const p95 = durations[Math.ceil(durations.length * 0.95) - 1];
if (p95 === undefined) throw new Error('performance sample is empty');

process.stdout.write(
  `${JSON.stringify({
    mode,
    p95Ms: p95,
    retainedHeapBytes: Math.max(0, heapAfter - heapBefore),
  })}\n`,
);
