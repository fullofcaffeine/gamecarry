import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';
import { developmentContract } from '../tools/development-contract.mjs';

const appRoot = path.resolve(
  path.dirname(fileURLToPath(import.meta.url)),
  '..',
);
const projectRoot = path.resolve(appRoot, '../..');

test('development HXML matches the immutable repository pins', () => {
  const descriptor = readFileSync(
    path.join(projectRoot, 'haxe_libraries/genes-ts.hxml'),
    'utf8',
  );
  const developmentHxml = readFileSync(
    path.join(appRoot, 'build.dev.hxml'),
    'utf8',
  );
  const toolingLock = JSON.parse(
    readFileSync(
      path.join(projectRoot, 'vendor/genes-ts-tooling/source.lock.json'),
      'utf8',
    ),
  );

  assert.match(descriptor, new RegExp(developmentContract.genesCommit, 'u'));
  assert.match(
    developmentHxml,
    new RegExp(developmentContract.genesCommit, 'u'),
  );
  assert.match(
    developmentHxml,
    new RegExp(`helder\\.set/${developmentContract.helderSetVersion}/`, 'u'),
  );
  assert.equal(toolingLock.commit, developmentContract.toolingCommit);
  assert.deepEqual(
    developmentContract.haxeLibraries.map((library) => library.source),
    [
      `gh://github.com/fullofcaffeine/genes-ts#${developmentContract.genesCommit}`,
      `haxelib:/helder.set#${developmentContract.helderSetVersion}`,
    ],
  );
  assert.equal(
    developmentContract.haxeLibraries.some((library) =>
      library.source.includes('reflaxe.rust'),
    ),
    false,
    'Renderer startup must not acquire the unrelated Rust compiler backend.',
  );
});
