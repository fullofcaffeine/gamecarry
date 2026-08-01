import assert from 'node:assert/strict';

import { appRouter } from '../runtime/app-router.js';
import { handwrittenRouter } from '../runtime/handwritten-router.js';

const context = { requestId: 'request-pr0' };
const generatedCaller = appRouter.createCaller(context);
const handwrittenCaller = handwrittenRouter.createCaller(context);

const generatedCatalog = await generatedCaller.archive.catalog('runtime');
const handwrittenCatalog = await handwrittenCaller.archive.catalog('runtime');
assert.deepEqual(generatedCatalog, handwrittenCatalog);

const generatedDelete = await generatedCaller.archive.delete(9);
const handwrittenDelete = await handwrittenCaller.archive.delete(9);
assert.deepEqual(generatedDelete, handwrittenDelete);

console.log('official tRPC generated and handwritten routers agree');
