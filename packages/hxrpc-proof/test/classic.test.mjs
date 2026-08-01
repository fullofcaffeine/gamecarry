import assert from 'node:assert/strict';

import {
  listArchives,
  parseListArchivesInput,
  parseRenameArchiveInput,
  renameArchive,
} from '../classic-gen/index.js';

const input = parseListArchivesInput({ ownerId: 'owner-demo' });
assert.equal(listArchives(input).archives.length, 2);

const renamed = renameArchive(
  parseRenameArchiveInput({
    ownerId: 'owner-demo',
    archiveId: 'archive-2',
    displayName: 'Classic output',
  }),
);
assert.equal(renamed.archive.displayName, 'Classic output');

assert.throws(
  () =>
    parseRenameArchiveInput({
      ownerId: 'owner-demo',
      archiveId: 'archive-2',
      displayName: '',
    }),
  /Expected a non-empty string/,
);
