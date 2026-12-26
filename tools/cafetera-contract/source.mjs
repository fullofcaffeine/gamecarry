import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { lstat, mkdtemp, mkdir, readFile, readdir, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { TextDecoder } from 'node:util';
import { fileURLToPath } from 'node:url';

export const toolRoot = fileURLToPath(new URL('./', import.meta.url));
export const projectRoot = path.resolve(toolRoot, '../..');
const sourceLockKeys = Object.freeze([
  'schema',
  'sourceId',
  'gitRevision',
  'gitTree',
  'haxeVersion',
  'fixtureSha256',
]);

/**
 * Parses one canonical JSON value.
 *
 * Requiring its canonical JSON spelling also rejects duplicate keys: JSON.parse
 * would otherwise silently retain only the last duplicate.
 */
export function parseCanonicalJson(source) {
  const parsed = JSON.parse(source);
  assert.equal(source, `${JSON.stringify(parsed, null, 2)}\n`);
  return parsed;
}

/** Parses the source lock as one closed, canonical record. */
export function parseSourceLock(source) {
  const parsed = parseCanonicalJson(source);
  assert.deepEqual(Object.keys(parsed), sourceLockKeys);
  assert.equal(parsed.schema, 'gamecarry.cafetera-source-lock@1');
  assert.match(parsed.sourceId, /^cafetera:source:[a-z0-9][a-z0-9-]*$/u);
  assert.match(parsed.gitRevision, /^[0-9a-f]{40}$/u);
  assert.match(parsed.gitTree, /^[0-9a-f]{40}$/u);
  assert.match(parsed.haxeVersion, /^[0-9]+\.[0-9]+\.[0-9]+$/u);
  assert.match(parsed.fixtureSha256, /^(?:PENDING|[0-9a-f]{64})$/u);
  return Object.freeze(parsed);
}

export const sourceLockText = await readFile(
  path.join(toolRoot, 'source.lock.json'),
  'utf8',
);
export const sourceLock = parseSourceLock(sourceLockText);

/**
 * The Cafetera source folders that GameCarry compiles against.
 *
 * Every GameCarry build and check script takes the list from here, so a
 * Cafetera module move needs one edit. Each path is relative to the root of the
 * locked Cafetera tree. Cafetera has no manifest of these folders for
 * consumers; the list follows the `-cp` lines of its own `cli-base.hxml`.
 *
 * `native-src` holds code that needs a real host, such as the process runtime.
 * Haxe compiles only the types that a program names, so a script that does not
 * use a folder gets nothing from it.
 */
export const cafeteraClassPaths = Object.freeze([
  'src',
  'tools/projection_sdk/src',
  'tools/support/src',
  'modules/system/agentspec/src',
  'modules/system/application_profile/src',
  'modules/system/cml_authoring/src',
  'modules/system/effect_policy/src',
  'modules/system/effect_policy/native-src',
  'modules/system/headless/src',
  'modules/system/simulation/src',
  'modules/system/test_strategy/src',
  'modules/system/workspace_layout/src',
]);

/** Returns the Haxe `-cp` arguments for the Cafetera tree at `sourceRoot`. */
export function cafeteraClassPathArgs(sourceRoot) {
  return cafeteraClassPaths.flatMap((relative) => [
    '-cp',
    path.join(sourceRoot, relative),
  ]);
}

/**
 * Runs one native command and returns stdout, failing with the original output.
 * This helper records process evidence only; a zero exit code does not prove a
 * Caf operation or deployment succeeded.
 */
export function runChecked(command, args, options = {}) {
  const result = spawnSync(command, args, {
    cwd: projectRoot,
    encoding: 'utf8',
    ...options,
  });
  if (result.error) {
    throw result.error;
  }
  if (result.status !== 0) {
    process.stderr.write(result.stdout ?? '');
    process.stderr.write(result.stderr ?? '');
    throw new Error(`${command} failed with exit code ${result.status ?? 1}`);
  }
  return (result.stdout ?? '').trimEnd();
}

function runCheckedBytes(command, args, options = {}) {
  const result = spawnSync(command, args, {
    cwd: projectRoot,
    encoding: null,
    ...options,
  });
  if (result.error) {
    throw result.error;
  }
  if (result.status !== 0) {
    process.stderr.write(result.stdout ?? Buffer.alloc(0));
    process.stderr.write(result.stderr ?? Buffer.alloc(0));
    throw new Error(`${command} failed with exit code ${result.status ?? 1}`);
  }
  return result.stdout ?? Buffer.alloc(0);
}

export function portablePathIdentity(value) {
  return value.normalize('NFC').toLowerCase();
}

/** Validates portable repository-relative identities without touching a host path. */
export function validatePortableRelativePaths(paths) {
  const exactPaths = new Set();
  const portablePaths = new Map();

  for (const value of paths) {
    assert.equal(value, value.normalize('NFC'));
    assert.equal(path.posix.isAbsolute(value), false);
    assert.equal(value.includes('\\'), false);
    const segments = value.split('/');
    assert.ok(
      segments.length > 0 &&
        segments.every(
          (segment) =>
            segment.length > 0 && segment !== '.' && segment !== '..',
        ),
      `Unsafe source path ${value}.`,
    );
    assert.equal(exactPaths.has(value), false, `Duplicate path ${value}.`);
    exactPaths.add(value);

    const portableIdentity = portablePathIdentity(value);
    const previous = portablePaths.get(portableIdentity);
    assert.equal(
      previous,
      undefined,
      `Portable path collision between ${previous} and ${value}.`,
    );
    portablePaths.set(portableIdentity, value);
  }

  return Object.freeze(
    [...paths].sort((left, right) =>
      Buffer.compare(Buffer.from(left), Buffer.from(right)),
    ),
  );
}

/** Validates the complete committed tree before any archive bytes are opened. */
export function validateSourceTreeEntries(entries) {
  assert.ok(entries.length > 0, 'The selected Cafetera tree is empty.');
  validatePortableRelativePaths(entries.map((entry) => entry.path));
  for (const entry of entries) {
    assert.equal(
      entry.type,
      'blob',
      `Unsupported Git object at ${entry.path}.`,
    );
    assert.ok(
      entry.mode === '100644' || entry.mode === '100755',
      `Unsupported Git mode ${entry.mode} at ${entry.path}.`,
    );
    assert.match(entry.objectId, /^[0-9a-f]{40}$/u);
  }

  return Object.freeze(
    [...entries].sort((left, right) =>
      Buffer.compare(Buffer.from(left.path), Buffer.from(right.path)),
    ),
  );
}

function readSourceTreeEntries(sourceRepository) {
  const output = runCheckedBytes('git', [
    '-C',
    sourceRepository,
    'ls-tree',
    '-rz',
    '--full-tree',
    sourceLock.gitRevision,
  ]);
  const decoder = new TextDecoder('utf-8', { fatal: true });
  const entries = [];
  let start = 0;
  for (let index = 0; index < output.length; index += 1) {
    if (output[index] !== 0) continue;
    const row = decoder.decode(output.subarray(start, index));
    start = index + 1;
    if (row.length === 0) continue;
    const separator = row.indexOf('\t');
    assert.notEqual(separator, -1, 'Malformed git ls-tree row.');
    const [mode, type, objectId] = row.slice(0, separator).split(' ');
    entries.push({
      mode,
      type,
      objectId,
      path: row.slice(separator + 1),
    });
  }
  assert.equal(start, output.length, 'Unterminated git ls-tree output.');
  return validateSourceTreeEntries(entries);
}

function gitBlobId(bytes) {
  return createHash('sha1')
    .update(`blob ${bytes.length}\0`)
    .update(bytes)
    .digest('hex');
}

async function readExtractedManifest(root, relative = '') {
  const directory = path.join(root, relative);
  const entries = await readdir(directory, { withFileTypes: true });
  const manifest = [];
  for (const entry of entries) {
    const childRelative = relative
      ? path.posix.join(relative, entry.name)
      : entry.name;
    const childPath = path.join(root, childRelative);
    const stats = await lstat(childPath);
    if (stats.isDirectory()) {
      manifest.push(...(await readExtractedManifest(root, childRelative)));
      continue;
    }
    assert.equal(
      stats.isFile(),
      true,
      `Unsafe extracted entry ${childRelative}.`,
    );
    const bytes = await readFile(childPath);
    manifest.push({
      mode: stats.mode & 0o111 ? '100755' : '100644',
      objectId: gitBlobId(bytes),
      path: childRelative,
      type: 'blob',
    });
  }
  return manifest;
}

async function verifyExtractedManifest(sourceRoot, expectedEntries) {
  const actualEntries = validateSourceTreeEntries(
    await readExtractedManifest(sourceRoot),
  );
  assert.deepEqual(actualEntries, expectedEntries);
}

/**
 * Exports the exact locked Cafetera Git object and supplies its temporary root.
 * The sibling checkout is only a lookup binding: its branch, dirty files, and
 * absolute path never become source identity or generated provenance.
 */
export async function withSelectedCafetera(useSource) {
  const sourceRepository = process.env.CAFETERA_SOURCE_REPOSITORY
    ? path.resolve(process.env.CAFETERA_SOURCE_REPOSITORY)
    : path.resolve(projectRoot, '../cafetera');
  const selectedCommit = runChecked('git', [
    '-C',
    sourceRepository,
    'rev-parse',
    `${sourceLock.gitRevision}^{commit}`,
  ]);
  const selectedTree = runChecked('git', [
    '-C',
    sourceRepository,
    'rev-parse',
    `${sourceLock.gitRevision}^{tree}`,
  ]);
  assert.equal(selectedCommit, sourceLock.gitRevision);
  assert.equal(selectedTree, sourceLock.gitTree);
  assert.equal(runChecked('haxe', ['--version']), sourceLock.haxeVersion);
  const expectedEntries = readSourceTreeEntries(sourceRepository);

  const temporaryRoot = await mkdtemp(
    path.join(tmpdir(), 'gamecarry-cafetera-source-'),
  );
  const sourceRoot = path.join(temporaryRoot, 'source');
  const archivePath = path.join(temporaryRoot, 'cafetera.tar');

  try {
    await mkdir(sourceRoot);
    runChecked('git', [
      '-C',
      sourceRepository,
      'archive',
      '--format=tar',
      '--output',
      archivePath,
      sourceLock.gitRevision,
    ]);
    runChecked('tar', ['-xf', archivePath, '-C', sourceRoot]);
    await verifyExtractedManifest(sourceRoot, expectedEntries);
    return await useSource(sourceRoot, expectedEntries);
  } finally {
    await rm(temporaryRoot, { force: true, recursive: true });
  }
}
