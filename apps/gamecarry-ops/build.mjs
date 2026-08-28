import { createHash } from 'node:crypto';
import { lstat, readdir, readFile, rm } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  projectRoot,
  runChecked,
  sourceLock,
  withSelectedCafetera,
} from '../../tools/cafetera-contract/source.mjs';

const appRoot = fileURLToPath(new URL('./', import.meta.url));
const generatedRoot = path.join(appRoot, 'src-gen');
const outputRoot = path.join(appRoot, 'dist');

async function sourceFiles(relative) {
  const absolute = path.join(projectRoot, relative);
  const metadata = await lstat(absolute);
  if (metadata.isSymbolicLink()) {
    throw new Error(`implementation inventory rejects symlinks: ${relative}`);
  }
  if (metadata.isFile()) return [relative];
  if (!metadata.isDirectory()) {
    throw new Error(
      `implementation inventory rejects special files: ${relative}`,
    );
  }
  const entries = await readdir(absolute);
  entries.sort();
  const files = [];
  for (const entry of entries) {
    files.push(...(await sourceFiles(path.posix.join(relative, entry))));
  }
  return files;
}

async function implementationDigest() {
  const roots = [
    'apps/gamecarry-ops/build.mjs',
    'apps/gamecarry-ops/package.json',
    'apps/gamecarry-ops/src',
    'apps/gamecarry-ops/tsconfig.json',
    'caf',
    'haxe_libraries/genes-ts.hxml',
    'haxe_libraries/html-entities.hxml',
    'haxe_libraries/hxnodejs.hxml',
    'haxe_libraries/tink_anon.hxml',
    'haxe_libraries/tink_core.hxml',
    'haxe_libraries/tink_hxx.hxml',
    'haxe_libraries/tink_macro.hxml',
    'haxe_libraries/tink_parse.hxml',
    'packages/gamecarry-ops-hx/src',
    'tools/cafetera-contract/source.lock.json',
    'tools/cafetera-contract/source.mjs',
  ];
  const files = [];
  for (const root of roots) files.push(...(await sourceFiles(root)));
  files.sort();
  const records = [];
  for (const relative of files) {
    const contents = await readFile(path.join(projectRoot, relative));
    records.push({
      path: relative,
      sha256: createHash('sha256').update(contents).digest('hex'),
    });
  }
  return `sha256:${createHash('sha256').update(JSON.stringify(records)).digest('hex')}`;
}

await rm(generatedRoot, { force: true, recursive: true });
await rm(outputRoot, { force: true, recursive: true });

const implementation = await implementationDigest();
await withSelectedCafetera(async (cafeteraRoot) => {
  runChecked('haxe', [
    '-lib',
    'genes-ts',
    '-lib',
    'hxnodejs',
    '-lib',
    'tink_hxx',
    '-cp',
    path.join(cafeteraRoot, 'src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/cml_authoring/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/cafops/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/effect_policy/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/process_adapter_runtime/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/agentspec/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/application_contract/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/application_profile/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/application_surface/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/craft_convention_profile/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/infra_profile/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/ops_intent/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/tool_plan/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/test_strategy/src'),
    '-cp',
    projectRoot,
    '-cp',
    path.join(projectRoot, 'packages/gamecarry-ops-hx/src'),
    '-cp',
    path.join(appRoot, 'src'),
    '--main',
    'gamecarry.ops.cli.Main',
    '--macro',
    'nullSafety("caf", Strict)',
    '--macro',
    'nullSafety("gamecarry", Strict)',
    '-js',
    path.join(generatedRoot, 'index.ts'),
    '-D',
    'genes.ts',
    '-D',
    `gamecarry.ops.implementation_digest=${implementation}`,
    '-D',
    `gamecarry.ops.cafetera_revision=${sourceLock.gitRevision}`,
    '-debug',
  ]);
});

runChecked('pnpm', ['exec', 'tsc', '-p', path.join(appRoot, 'tsconfig.json')]);
