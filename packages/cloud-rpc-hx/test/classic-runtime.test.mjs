import assert from 'node:assert/strict';

import { createProofRouter } from '../classic-gen/index.js';

const caller = createProofRouter().createCaller({
  requestId: 'request-classic',
});

assert.deepEqual(await caller.archive.catalog('classic'), {
  value: 'classic',
  requestId: 'request-classic',
});
assert.deepEqual(await caller.archive.delete(5), {
  accepted: true,
  requestId: 'request-classic',
});

console.log('classic ESM router factory uses the official tRPC runtime');
