import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const corpusUrl = new URL(
  './fixtures/synthetic-bedrock-v1/corpus.json',
  import.meta.url,
);
const corpus = JSON.parse(await readFile(corpusUrl, 'utf8'));

assert.equal(corpus.formatVersion, 'gamecarry.minecraft.synthetic-corpus@1');
assert.equal(corpus.license, 'CC0-1.0');
assert.match(corpus.provenance, /Authored from scratch/);
assert.equal(corpus.cases.length, 5);

const requiredCases = new Set([
  'complete-world-with-local-packs',
  'global-pack-families',
  'duplicate-pack-identity',
  'malformed-and-partial-worlds',
  'unicode-and-excluded-siblings',
]);
const seenPaths = new Set();
const statuses = new Set();
const kinds = new Set();

const windowsReservedNames = /^(con|prn|aux|nul|com[1-9]|lpt[1-9])(?:\.|$)/i;
const forbiddenSegmentCharacters = /[<>:"|?*\u0000-\u001f]/u;

function validatePortablePath(path) {
  assert.equal(typeof path, 'string');
  assert.ok(
    path.length > 0 && path.length <= 1024,
    `${path} has an invalid length`,
  );
  assert.equal(path.startsWith('/'), false, `${path} must be relative`);
  assert.equal(path.startsWith('//'), false, `${path} must not be a UNC path`);
  assert.equal(
    path.includes('\\'),
    false,
    `${path} must use portable separators`,
  );
  assert.equal(path.normalize('NFC'), path, `${path} must be NFC`);
  for (const segment of path.split('/')) {
    assert.ok(
      segment.length > 0 && segment.length <= 255,
      `${path} has an invalid segment length`,
    );
    assert.ok(
      segment !== '.' && segment !== '..',
      `${path} must not contain dot segments`,
    );
    assert.equal(
      forbiddenSegmentCharacters.test(segment),
      false,
      `${path} has a forbidden character`,
    );
    assert.equal(
      /[. ]$/u.test(segment),
      false,
      `${path} has a trailing dot or space`,
    );
    assert.equal(
      windowsReservedNames.test(segment),
      false,
      `${path} has a reserved name`,
    );
  }
}

function entryBytes(entry) {
  const hasText = typeof entry.contentUtf8 === 'string';
  const hasBase64 = typeof entry.contentBase64 === 'string';
  assert.notEqual(
    hasText,
    hasBase64,
    `${entry.path} needs exactly one content encoding`,
  );
  if (hasText) return Buffer.from(entry.contentUtf8, 'utf8');
  const bytes = Buffer.from(entry.contentBase64, 'base64');
  assert.equal(
    bytes.toString('base64'),
    entry.contentBase64,
    `${entry.path} has noncanonical base64`,
  );
  return bytes;
}

for (const invalidPath of [
  '/absolute',
  '//server/share',
  'C:/Users/alice/world',
  './world',
  '../world',
  'world//db',
  'world/',
  'world/control\u0001',
  'world/name.',
  'world/name ',
  'world/CON',
  'world/question?',
])
  assert.throws(
    () => validatePortablePath(invalidPath),
    undefined,
    invalidPath,
  );

for (const fixture of corpus.cases) {
  assert.ok(
    requiredCases.delete(fixture.id),
    `unexpected or duplicate case ${fixture.id}`,
  );
  assert.ok(
    fixture.purpose.length > 20,
    `${fixture.id} needs a useful purpose`,
  );
  assert.ok(fixture.entries.length > 0, `${fixture.id} needs observed entries`);
  for (const entry of fixture.entries) {
    assert.ok(entry.kind === 'directory' || entry.kind === 'file');
    validatePortablePath(entry.path);
    const occurrence = `${fixture.id}:${entry.path}`;
    assert.ok(!seenPaths.has(occurrence), `${occurrence} is duplicated`);
    seenPaths.add(occurrence);
    if (entry.kind === 'file') entryBytes(entry);
    else {
      assert.equal('contentUtf8' in entry, false);
      assert.equal('contentBase64' in entry, false);
    }
  }
  for (const key of ['inventory', 'groups', 'projections', 'restorePlans'])
    assert.ok(
      Array.isArray(fixture.expected[key]),
      `${fixture.id} lacks expected ${key}`,
    );
  const inventoryIds = new Set(
    fixture.expected.inventory.map((item) => item.id),
  );
  assert.equal(
    inventoryIds.size,
    fixture.expected.inventory.length,
    `${fixture.id} has duplicate inventory IDs`,
  );
  const groupIds = new Set(fixture.expected.groups.map((group) => group.id));
  assert.equal(
    groupIds.size,
    fixture.expected.groups.length,
    `${fixture.id} has duplicate group IDs`,
  );
  for (const group of fixture.expected.groups)
    for (const member of group.members)
      assert.ok(
        inventoryIds.has(member),
        `${fixture.id} group ${group.id} cites unknown member ${member}`,
      );
  for (const projection of fixture.expected.projections)
    assert.ok(
      inventoryIds.has(projection.sourceGroup) ||
        groupIds.has(projection.sourceGroup),
      `${fixture.id} projection cites unknown source ${projection.sourceGroup}`,
    );
  for (const plan of fixture.expected.restorePlans)
    assert.ok(
      inventoryIds.has(plan.sourceGroup) || groupIds.has(plan.sourceGroup),
      `${fixture.id} restore plan cites unknown source ${plan.sourceGroup}`,
    );
  for (const item of fixture.expected.inventory) {
    assert.ok(
      item.evidencePaths.length > 0,
      `${item.id} needs source evidence`,
    );
    let observedSize = 0;
    for (const path of item.evidencePaths) {
      const entry = fixture.entries.find(
        (candidate) => candidate.path === path,
      );
      assert.ok(entry, `${item.id} cites unknown evidence ${path}`);
      assert.equal(
        entry.kind,
        'file',
        `${item.id} evidence ${path} must be a file`,
      );
      observedSize += entryBytes(entry).length;
    }
    assert.equal(
      item.sizeBytes,
      String(observedSize),
      `${item.id} has the wrong byte size`,
    );
    if (item.identity) {
      const manifestEntry = fixture.entries.find(
        (entry) =>
          item.evidencePaths.includes(entry.path) &&
          entry.path.endsWith('/manifest.json'),
      );
      assert.ok(manifestEntry, `${item.id} identity needs manifest evidence`);
      const manifest = JSON.parse(manifestEntry.contentUtf8);
      assert.ok(
        Array.isArray(manifest.modules) && manifest.modules.length > 0,
        `${item.id} needs at least one module`,
      );
      assert.equal(
        manifest.header.uuid,
        item.identity.uuid,
        `${item.id} has the wrong UUID`,
      );
      assert.deepEqual(
        manifest.header.version,
        item.identity.version,
        `${item.id} has the wrong version`,
      );
      const expectedModuleType =
        item.kind === 'globalResourcePack' || item.kind === 'worldResourcePack'
          ? 'resources'
          : item.kind === 'skinPack'
            ? 'skin_pack'
            : 'data';
      assert.equal(
        manifest.modules[0].type,
        expectedModuleType,
        `${item.id} has the wrong module type`,
      );
      if (item.kind === 'skinPack') {
        const skinsEntry = fixture.entries.find(
          (entry) =>
            item.evidencePaths.includes(entry.path) &&
            entry.path.endsWith('/skins.json'),
        );
        assert.ok(skinsEntry, `${item.id} needs synthetic skin metadata`);
        const skins = JSON.parse(skinsEntry.contentUtf8);
        assert.ok(
          skins.skins.length > 0,
          `${item.id} needs one synthetic skin`,
        );
        const texturePath = skinsEntry.path.replace(
          /skins\.json$/u,
          skins.skins[0].texture,
        );
        const textureEntry = fixture.entries.find(
          (entry) => entry.path === texturePath,
        );
        assert.ok(textureEntry, `${item.id} cites a missing skin texture`);
        assert.deepEqual(
          [...entryBytes(textureEntry).subarray(0, 8)],
          [137, 80, 78, 71, 13, 10, 26, 10],
          `${item.id} texture must be a PNG`,
        );
      }
    }
    kinds.add(item.kind);
    statuses.add(item.status);
  }
  for (const category of ['excluded', 'unknown'])
    for (const classification of fixture.expected[category] ?? []) {
      assert.ok(
        classification.reason.length > 0,
        `${classification.path} needs a reason`,
      );
      assert.ok(
        fixture.entries.some((entry) => entry.path === classification.path),
        `${fixture.id} ${category} path ${classification.path} was not observed`,
      );
    }
  const classifiedPaths = new Set([
    ...fixture.expected.inventory.flatMap((item) => item.evidencePaths),
    ...(fixture.expected.excluded ?? []).map((item) => item.path),
    ...(fixture.expected.unknown ?? []).map((item) => item.path),
  ]);
  for (const entry of fixture.entries)
    if (entry.kind === 'file')
      assert.ok(
        classifiedPaths.has(entry.path),
        `${fixture.id} does not classify ${entry.path}`,
      );
}

assert.equal(
  requiredCases.size,
  0,
  `missing cases: ${[...requiredCases].join(', ')}`,
);
for (const kind of [
  'world',
  'worldBehaviorPack',
  'worldResourcePack',
  'globalBehaviorPack',
  'globalResourcePack',
  'skinPack',
])
  assert.ok(kinds.has(kind), `missing artifact kind ${kind}`);
for (const status of [
  'supported',
  'reviewRequired',
  'ambiguousIdentity',
  'malformed',
  'partial',
])
  assert.ok(statuses.has(status), `missing policy status ${status}`);

const observedFixtureText = JSON.stringify(
  corpus.cases.map((fixture) => fixture.entries),
);
for (const forbidden of [
  '/Users/',
  'C:\\',
  'C:/',
  'AppData',
  'Marketplace',
  'accessToken',
  'refreshToken',
])
  assert.equal(
    observedFixtureText.includes(forbidden),
    false,
    `fixture leaked forbidden text ${forbidden}`,
  );

process.stdout.write(
  'Verified the synthetic Bedrock fixture corpus and expected decisions.\n',
);
