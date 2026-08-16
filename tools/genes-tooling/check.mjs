import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFile, stat } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const directory = fileURLToPath(
  new URL('../../vendor/genes-ts-tooling/', import.meta.url),
);
const lock = JSON.parse(
  await readFile(path.join(directory, 'source.lock.json'), 'utf8'),
);
const expectedFields = [
  'archive',
  'archiveBytes',
  'archiveSha256',
  'commit',
  'package',
  'repository',
  'repositoryTree',
  'schemaVersion',
  'toolingTree',
  'version',
];

assert.deepEqual(Object.keys(lock).sort(), expectedFields);
assert.equal(lock.schemaVersion, 1);
assert.equal(lock.package, '@genes-ts/tooling');
assert.match(lock.version, /^\d+\.\d+\.\d+$/u);
assert.match(lock.commit, /^[0-9a-f]{40}$/u);
assert.match(lock.repositoryTree, /^[0-9a-f]{40}$/u);
assert.match(lock.toolingTree, /^[0-9a-f]{40}$/u);
assert.match(lock.archive, /^genes-ts-tooling-[0-9.]+-[0-9a-f]{40}\.tgz$/u);
assert.match(lock.archiveSha256, /^[0-9a-f]{64}$/u);

const archive = path.join(directory, lock.archive);
const bytes = await readFile(archive);
const metadata = await stat(archive);
assert.equal(metadata.size, lock.archiveBytes);
assert.equal(
  createHash('sha256').update(bytes).digest('hex'),
  lock.archiveSha256,
);

process.stdout.write(
  `Verified ${lock.package} ${lock.version} from ${lock.commit} (${lock.archiveSha256}).\n`,
);
