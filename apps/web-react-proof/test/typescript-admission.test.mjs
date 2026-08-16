import assert from 'node:assert/strict';
import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { validateTypeScriptCandidate } from '../tools/typescript-admission.mjs';

function fixture(source, stale = '') {
  const root = mkdtempSync(path.join(os.tmpdir(), 'gamecarry-ts-admission-'));
  const candidate = path.join(root, '.candidate/index.tsx');
  mkdirSync(path.dirname(candidate), { recursive: true });
  mkdirSync(path.join(root, 'src-gen'), { recursive: true });
  writeFileSync(candidate, source);
  writeFileSync(path.join(root, 'src-gen/index.tsx'), stale);
  writeFileSync(
    path.join(root, 'tsconfig.json'),
    JSON.stringify({
      compilerOptions: { strict: true, noEmit: true, jsx: 'react-jsx' },
    }),
  );
  return {
    root,
    tree: {
      logicalOutputRoot: 'src-gen',
      files: [{ logicalPath: 'src-gen/index.tsx', physicalPath: candidate }],
    },
  };
}

test('admits a strict candidate at its logical public path', () => {
  const value = fixture('export const count: number = 1;\n');
  try {
    assert.deepEqual(
      validateTypeScriptCandidate({
        tree: value.tree,
        projectRoot: value.root,
        tsconfigPath: path.join(value.root, 'tsconfig.json'),
        signal: new AbortController().signal,
      }),
      { ok: true },
    );
  } finally {
    rmSync(value.root, { recursive: true, force: true });
  }
});

test('rejects the candidate without reading a valid stale public file', () => {
  const value = fixture(
    'export const count: number = "wrong";\n',
    'export const count: number = 1;\n',
  );
  try {
    const result = validateTypeScriptCandidate({
      tree: value.tree,
      projectRoot: value.root,
      tsconfigPath: path.join(value.root, 'tsconfig.json'),
      signal: new AbortController().signal,
    });
    assert.equal(result.ok, false);
    assert.equal(result.diagnostic.code, 'STRICT_TYPESCRIPT_REJECTED');
    assert.equal(JSON.stringify(result).includes('.candidate'), false);
  } finally {
    rmSync(value.root, { recursive: true, force: true });
  }
});
