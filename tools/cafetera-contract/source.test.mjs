import assert from 'node:assert/strict';
import {
  parseSourceLock,
  sourceLock,
  validateSourceTreeEntries,
} from './source.mjs';

function canonicalLock(overrides = {}) {
  return `${JSON.stringify({ ...sourceLock, ...overrides }, null, 2)}\n`;
}

function entry(path, overrides = {}) {
  return {
    mode: '100644',
    type: 'blob',
    objectId: '0123456789abcdef0123456789abcdef01234567',
    path,
    ...overrides,
  };
}

assert.deepEqual(parseSourceLock(canonicalLock()), sourceLock);
assert.throws(() =>
  parseSourceLock(
    `${JSON.stringify({ ...sourceLock, checkoutPath: '../cafetera' }, null, 2)}\n`,
  ),
);
assert.throws(() =>
  parseSourceLock(
    canonicalLock().replace(
      '  "sourceId":',
      '  "sourceId": "cafetera:source:duplicate",\n  "sourceId":',
    ),
  ),
);
assert.throws(() => parseSourceLock(JSON.stringify(sourceLock)));

assert.deepEqual(validateSourceTreeEntries([entry('src/caf/Main.hx')]), [
  entry('src/caf/Main.hx'),
]);
assert.throws(() =>
  validateSourceTreeEntries([entry('src/Link.hx', { mode: '120000' })]),
);
assert.throws(() =>
  validateSourceTreeEntries([
    entry('vendor/module', { mode: '160000', type: 'commit' }),
  ]),
);
assert.throws(() => validateSourceTreeEntries([entry('../escape.hx')]));
assert.throws(() => validateSourceTreeEntries([entry('src\\escape.hx')]));
assert.throws(() =>
  validateSourceTreeEntries([entry('src/Main.hx'), entry('SRC/main.hx')]),
);
assert.throws(() =>
  validateSourceTreeEntries([entry('src/café.hx'), entry('src/café.hx')]),
);

process.stdout.write('Cafetera source-boundary negative controls passed.\n');
