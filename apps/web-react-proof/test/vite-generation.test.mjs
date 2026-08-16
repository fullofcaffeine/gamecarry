import assert from 'node:assert/strict';
import test from 'node:test';
import { chooseViteUpdate, notifyVite } from '../tools/vite-generation.mjs';

function accepted(files, entryChanged = false) {
  return { files, entryChanged };
}

test('uses a React update for one accepted TSX body change', () => {
  assert.deepEqual(
    chooseViteUpdate(
      accepted({
        created: [],
        updated: ['apps/web-react-proof/src-gen/index.tsx'],
        deleted: [],
      }),
      'apps/web-react-proof/src-gen',
    ),
    { kind: 'react-update', path: '/src-gen/index.tsx' },
  );
});

test('uses a full reload for structural and multi-module changes', () => {
  assert.deepEqual(
    chooseViteUpdate(
      accepted({
        created: ['apps/web-react-proof/src-gen/New.tsx'],
        updated: ['apps/web-react-proof/src-gen/index.tsx'],
        deleted: [],
      }),
      'apps/web-react-proof/src-gen',
    ),
    { kind: 'full-reload' },
  );
});

test('does not reload when accepted generated source did not change', () => {
  assert.deepEqual(
    chooseViteUpdate(
      accepted({
        created: [],
        updated: [],
        deleted: [],
      }),
      'apps/web-react-proof/src-gen',
    ),
    { kind: 'none' },
  );
});

test('sends the resolved Vite module URL for a React update', () => {
  const sent = [];
  const invalidated = [];
  const module = { url: '/.genes/renderer/test/generated/View.tsx' };
  const server = {
    moduleGraph: {
      getModulesByFile: () => new Set([module]),
      invalidateModule: (value) => invalidated.push(value),
    },
    ws: { send: (value) => sent.push(value) },
  };
  const result = notifyVite(
    server,
    accepted({
      created: [],
      updated: ['apps/web-react-proof/.genes/renderer/test/generated/View.tsx'],
      deleted: [],
    }),
    '/workspace',
    'apps/web-react-proof/.genes/renderer/test/generated',
  );
  assert.equal(result.kind, 'react-update');
  assert.deepEqual(invalidated, [module]);
  assert.equal(sent[0].updates[0].path, module.url);
  assert.equal(sent[0].updates[0].acceptedPath, module.url);
});
