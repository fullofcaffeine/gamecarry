import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { lstat, mkdir, readFile, readdir, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const distRoot = path.join(root, 'dist');
const routePlan = JSON.parse(
  await readFile(path.join(root, '.site/release-route-plan.json'), 'utf8'),
);

assert.equal(routePlan.schemaVersion, 'gamecarry.landing-route-plan@1');
assert.equal(routePlan.deployable, 'gamecarry:deployable:web-landing');
assert.deepEqual(
  routePlan.routes.map((route) => route.path),
  ['/', '/download'],
  'The Haxe route plan must own exactly / and /download in publication order.',
);

function assertRelativeFile(relative, label) {
  assert.equal(path.isAbsolute(relative), false, `${label} must be relative.`);
  const normalized = path.posix.normalize(relative.replaceAll(path.sep, '/'));
  assert.equal(normalized, relative, `${label} must be normalized POSIX.`);
  assert.equal(
    normalized.startsWith('../'),
    false,
    `${label} must stay inside the static release.`,
  );
}

for (const route of routePlan.routes) {
  assert.equal(typeof route.path, 'string');
  assert.equal(typeof route.document, 'string');
  assert.equal(typeof route.browserEntry, 'boolean');
  assertRelativeFile(route.document, `Document for ${route.path}`);
}

async function filesUnder(directory, prefix = '') {
  const entries = await readdir(directory, { withFileTypes: true });
  entries.sort((left, right) => left.name.localeCompare(right.name));
  const files = [];

  for (const entry of entries) {
    const relative = prefix ? `${prefix}/${entry.name}` : entry.name;
    const absolute = path.join(directory, entry.name);
    if (entry.isDirectory()) {
      files.push(...(await filesUnder(absolute, relative)));
    } else if (entry.isFile()) {
      if (relative !== 'release-manifest.json') files.push(relative);
    } else {
      throw new Error(`Static release contains an unsafe entry: ${relative}`);
    }
  }

  return files;
}

const files = [];
for (const relative of await filesUnder(distRoot)) {
  assertRelativeFile(relative, 'Release file');
  const absolute = path.join(distRoot, relative);
  const metadata = await lstat(absolute);
  assert.equal(metadata.isFile(), true, `${relative} must be a regular file.`);
  const bytes = await readFile(absolute);
  files.push({
    path: relative,
    bytes: bytes.byteLength,
    sha256: createHash('sha256').update(bytes).digest('hex'),
  });
}

for (const route of routePlan.routes) {
  assert(
    files.some((file) => file.path === route.document),
    `Static release is missing ${route.document}.`,
  );
}

const manifest = {
  schemaVersion: 'gamecarry.static-release-manifest@1',
  deployable: routePlan.deployable,
  routes: routePlan.routes,
  files,
};

await mkdir(distRoot, { recursive: true });
await writeFile(
  path.join(distRoot, 'release-manifest.json'),
  `${JSON.stringify(manifest, null, 2)}\n`,
  'utf8',
);

process.stdout.write(
  `Recorded ${files.length} files for ${manifest.deployable}.\n`,
);
