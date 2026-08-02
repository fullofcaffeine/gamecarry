import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtemp, mkdir, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

export const toolRoot = fileURLToPath(new URL('./', import.meta.url));
export const projectRoot = path.resolve(toolRoot, '../..');
export const sourceLock = JSON.parse(
  await readFile(path.join(toolRoot, 'source.lock.json'), 'utf8'),
);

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
  if (result.status !== 0) {
    process.stderr.write(result.stdout ?? '');
    process.stderr.write(result.stderr ?? '');
    throw new Error(`${command} failed with exit code ${result.status ?? 1}`);
  }
  return (result.stdout ?? '').trimEnd();
}

/**
 * Exports the exact locked Cafetera Git object and supplies its temporary root.
 * The sibling checkout is only a lookup binding: its branch, dirty files, and
 * absolute path never become source identity or generated provenance.
 */
export async function withSelectedCafetera(useSource) {
  assert.equal(sourceLock.schema, 'gamecarry.cafetera-source-lock@1');
  assert.match(sourceLock.gitRevision, /^[0-9a-f]{40}$/u);
  assert.match(sourceLock.gitTree, /^[0-9a-f]{40}$/u);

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
    return await useSource(sourceRoot);
  } finally {
    await rm(temporaryRoot, { force: true, recursive: true });
  }
}
