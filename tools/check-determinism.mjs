import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readdir, readFile, rm, stat } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import {
  runCheckedCommand,
  withDirectoryLock,
} from './determinism-support.mjs';

const root = fileURLToPath(new URL('../', import.meta.url));
const lockDirectory = path.join(root, '.gamecarry', 'determinism.lock');
const privateBuildCaches = [
  'packages/native-tree-helper/.cargo-home',
  'packages/native-tree-helper/.cargo-target',
];
const outputs = [
  'packages/contracts-hx/src-gen',
  'packages/contracts-hx/dist',
  'packages/engine-hx/src-gen',
  'packages/engine-hx/classic-gen',
  'packages/engine-hx/dist',
  'packages/minecraft-bedrock-hx/src-gen',
  'packages/minecraft-bedrock-hx/classic-gen',
  'packages/minecraft-bedrock-hx/dist',
  'packages/native-tree-helper/dist',
  'packages/cloud-core-hx/src-gen',
  'packages/cloud-core-hx/dist',
  'packages/storage-dropbox-hx/src-gen',
  'packages/storage-dropbox-hx/dist',
  'packages/electron-hx/src-gen',
  'packages/react-native-hx/src-gen',
  'packages/expo-hx/src-gen',
  'packages/cloud-auth-hx/src-gen',
  'packages/cloud-auth-hx/dist',
  'packages/cloud-auth-better-auth/src-gen',
  'packages/cloud-auth-better-auth/dist',
  'packages/cloud-service-hx/src-gen',
  'packages/cloud-service-hx/dist',
  'packages/cloud-rpc-hx/ts-gen',
  'packages/cloud-rpc-hx/classic-gen',
  'packages/cloud-rpc-hx/schema-test-gen',
  'packages/cloud-rpc-hx/schema-test-classic-gen',
  'packages/cloud-rpc-hx/dist',
  'packages/platform-node/src-gen',
  'packages/platform-node/dist',
  'apps/cli/src-gen',
  'apps/cli/dist',
  'apps/gamecarry-ops/src-gen',
  'apps/gamecarry-ops/dist',
  'apps/web-react-proof/src-gen',
  'apps/web-react-proof/dist',
  'apps/desktop/src-gen',
  'apps/desktop/renderer/src-gen',
  'apps/desktop/dist-renderer',
  'apps/desktop/dist-electron',
  'apps/mobile/src-gen',
  'apps/mobile/dist',
  'apps/web-landing/src-gen',
  'apps/web-landing/dist-server',
  'apps/web-landing/.site',
  'apps/web-landing/dist',
  'fixtures/genes/tink-cli/src-gen',
];

function runPnpm(script) {
  const cli = process.env.npm_execpath;
  runCheckedCommand({
    command: cli === undefined ? 'pnpm' : process.execPath,
    args: cli === undefined ? [script] : [cli, script],
    cwd: root,
    label: `pnpm ${script}`,
  });
}

async function cleanOutputs() {
  for (const relative of [...privateBuildCaches, ...outputs]) {
    await rm(path.join(root, relative), { force: true, recursive: true });
  }
}

async function filesUnder(directory) {
  const absolute = path.join(root, directory);
  const entries = await readdir(absolute, { withFileTypes: true });
  const files = [];

  for (const entry of entries) {
    const relative = path.join(directory, entry.name);
    if (entry.isDirectory()) files.push(...(await filesUnder(relative)));
    else if (entry.isFile()) files.push(relative.replaceAll(path.sep, '/'));
  }

  return files;
}

async function manifest() {
  const files = [];
  for (const output of outputs) files.push(...(await filesUnder(output)));
  files.sort();

  const records = [];
  for (const relative of files) {
    const absolute = path.join(root, relative);
    const contents = await readFile(absolute);
    const metadata = await stat(absolute);
    records.push({
      path: relative,
      bytes: metadata.size,
      sha256: createHash('sha256').update(contents).digest('hex'),
    });
  }
  return records;
}

async function generate() {
  await cleanOutputs();
  runPnpm('build');
  runPnpm('test:strict-diagnostics');
  return manifest();
}

try {
  await withDirectoryLock(lockDirectory, async () => {
    const first = await generate();
    const second = await generate();

    assert(first.length > 0, 'Clean generation produced no files.');
    assert.deepEqual(
      second,
      first,
      'Generated output changed between clean builds.',
    );

    const digest = createHash('sha256')
      .update(JSON.stringify(first))
      .digest('hex');

    process.stdout.write(
      `Verified ${first.length} deterministic generated files (${digest}).\n`,
    );
  });
} catch (problem) {
  const message = problem instanceof Error ? problem.message : String(problem);
  process.stderr.write(`${message}\n`);
  process.exitCode = 1;
}
