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
    assert.equal(
      entry.path.startsWith('/'),
      false,
      `${entry.path} must be relative`,
    );
    assert.equal(
      entry.path.includes('\\'),
      false,
      `${entry.path} must use portable separators`,
    );
    assert.equal(
      entry.path.includes('..'),
      false,
      `${entry.path} must not traverse`,
    );
    assert.equal(
      entry.path.normalize('NFC'),
      entry.path,
      `${entry.path} must be NFC`,
    );
    const occurrence = `${fixture.id}:${entry.path}`;
    assert.ok(!seenPaths.has(occurrence), `${occurrence} is duplicated`);
    seenPaths.add(occurrence);
    if (entry.kind === 'file') assert.equal(typeof entry.contentUtf8, 'string');
    else assert.equal('contentUtf8' in entry, false);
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
    kinds.add(item.kind);
    statuses.add(item.status);
  }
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
