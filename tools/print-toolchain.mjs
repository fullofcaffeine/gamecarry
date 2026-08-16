import { execFileSync, spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('..', import.meta.url));
const pins = JSON.parse(
  readFileSync(new URL('../config/toolchain.json', import.meta.url), 'utf8'),
);

function run(command, args = []) {
  try {
    return execFileSync(command, args, {
      cwd: root,
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'pipe'],
    }).trim();
  } catch (error) {
    const stderr = error.stderr?.toString().trim();
    throw new Error(`${command} failed${stderr ? `: ${stderr}` : ''}`);
  }
}

function javaVersion() {
  const result = spawnSync('java', ['-version'], {
    cwd: root,
    encoding: 'utf8',
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  return [result.stdout, result.stderr]
    .map((part) => part?.trim())
    .filter(Boolean)
    .join('\n');
}

function packageVersion(name) {
  const packageJson = new URL(
    `../node_modules/${name}/package.json`,
    import.meta.url,
  );
  return JSON.parse(readFileSync(packageJson, 'utf8')).version;
}

function rustVersion(command, args) {
  const output = run(command, args);
  const release = output.match(/^release: ([^\n]+)$/m)?.[1] ?? 'unresolved';
  const commit =
    output.match(/^commit-hash: ([0-9a-f]+)$/m)?.[1] ?? 'unresolved';
  const host = output.match(/^host: ([^\n]+)$/m)?.[1] ?? 'unresolved';
  return { release, commit, host };
}

function githubRepository(descriptor) {
  const match = descriptor.match(
    /gh:\/\/github\.com\/([^"#\s]+\/[^"#\s]+)#[0-9a-f]{40}/,
  );
  return match ? `https://github.com/${match[1]}.git` : 'unresolved';
}

const genesDescriptor = readFileSync(
  new URL('../haxe_libraries/genes-ts.hxml', import.meta.url),
  'utf8',
);
const tinkCliDescriptor = readFileSync(
  new URL('../haxe_libraries/tink_cli.hxml', import.meta.url),
  'utf8',
);
const tinkChunkDescriptor = readFileSync(
  new URL('../haxe_libraries/tink_chunk.hxml', import.meta.url),
  'utf8',
);
const tinkCoreDescriptor = readFileSync(
  new URL('../haxe_libraries/tink_core.hxml', import.meta.url),
  'utf8',
);
const tinkIoDescriptor = readFileSync(
  new URL('../haxe_libraries/tink_io.hxml', import.meta.url),
  'utf8',
);
const hxnodejsDescriptor = readFileSync(
  new URL('../haxe_libraries/hxnodejs.hxml', import.meta.url),
  'utf8',
);
const haxeRustDescriptor = readFileSync(
  new URL('../haxe_libraries/reflaxe.rust.hxml', import.meta.url),
  'utf8',
);

const actual = {
  node: process.versions.node,
  pnpm: run('pnpm', ['--version']),
  haxe: run('haxe', ['--version']),
  lix: run('lix', ['--version']),
  lixPackage: packageVersion('lix'),
  typescript: packageVersion('typescript'),
  typesNode: packageVersion('@types/node'),
  rust: {
    ...rustVersion('rustc', ['-vV']),
    cargo: rustVersion('cargo', ['-Vv']),
  },
  haxeRust: {
    version:
      haxeRustDescriptor.match(/-D reflaxe\.rust=([^\s]+)/)?.[1] ??
      'unresolved',
    repository: githubRepository(haxeRustDescriptor),
    revision:
      haxeRustDescriptor.match(/reflaxe\.rust#([0-9a-f]{40})/)?.[1] ??
      'unresolved',
  },
  hxnodejs: {
    version:
      hxnodejsDescriptor.match(/-D hxnodejs=([^\s]+)/)?.[1] ?? 'unresolved',
    repository: githubRepository(hxnodejsDescriptor),
    revision:
      hxnodejsDescriptor.match(/hxnodejs#([0-9a-f]{40})/)?.[1] ?? 'unresolved',
  },
  genes: {
    version: genesDescriptor.match(/-D genes-ts=([^\s]+)/)?.[1] ?? 'unresolved',
    repository: githubRepository(genesDescriptor),
    revision:
      genesDescriptor.match(/genes-ts#([0-9a-f]{40})/)?.[1] ?? 'unresolved',
  },
  tinkChunk: {
    version:
      tinkChunkDescriptor.match(/-D tink_chunk=([^\s]+)/)?.[1] ?? 'unresolved',
    repository: githubRepository(tinkChunkDescriptor),
    revision:
      tinkChunkDescriptor.match(/tink_chunk#([0-9a-f]{40})/)?.[1] ??
      'unresolved',
  },
  tinkCore: {
    version:
      tinkCoreDescriptor.match(/-D tink_core=([^\s]+)/)?.[1] ?? 'unresolved',
    repository: githubRepository(tinkCoreDescriptor),
    revision:
      tinkCoreDescriptor.match(/tink_core#([0-9a-f]{40})/)?.[1] ?? 'unresolved',
  },
  tinkCli: {
    version:
      tinkCliDescriptor.match(/-D tink_cli=([^\s]+)/)?.[1] ?? 'unresolved',
    repository: githubRepository(tinkCliDescriptor),
    revision:
      tinkCliDescriptor.match(/tink_cli#([0-9a-f]{40})/)?.[1] ?? 'unresolved',
  },
  tinkIo: {
    version: tinkIoDescriptor.match(/-D tink_io=([^\s]+)/)?.[1] ?? 'unresolved',
    repository: githubRepository(tinkIoDescriptor),
    revision:
      tinkIoDescriptor.match(/tink_io#([0-9a-f]{40})/)?.[1] ?? 'unresolved',
  },
  java: {
    required: pins.java.required,
    detected: javaVersion()?.split('\n')[0] ?? null,
  },
};

const mismatches = [];
for (const key of [
  'node',
  'pnpm',
  'haxe',
  'lix',
  'lixPackage',
  'typescript',
  'typesNode',
]) {
  if (actual[key] !== pins[key]) {
    mismatches.push(`${key}: expected ${pins[key]}, got ${actual[key]}`);
  }
}

for (const dependency of [
  'haxeRust',
  'hxnodejs',
  'tinkChunk',
  'tinkCore',
  'tinkCli',
  'tinkIo',
]) {
  for (const key of ['version', 'repository', 'revision']) {
    if (actual[dependency][key] !== pins[dependency][key]) {
      mismatches.push(
        `${dependency}.${key}: expected ${pins[dependency][key]}, got ${actual[dependency][key]}`,
      );
    }
  }
}

for (const [actualKey, pinKey] of [
  ['release', 'release'],
  ['commit', 'commit'],
]) {
  if (actual.rust[actualKey] !== pins.rust[pinKey]) {
    mismatches.push(
      `rust.${actualKey}: expected ${pins.rust[pinKey]}, got ${actual.rust[actualKey]}`,
    );
  }
}

for (const [actualKey, pinKey] of [
  ['release', 'cargoRelease'],
  ['commit', 'cargoCommit'],
]) {
  if (actual.rust.cargo[actualKey] !== pins.rust[pinKey]) {
    mismatches.push(
      `rust.${pinKey}: expected ${pins.rust[pinKey]}, got ${actual.rust.cargo[actualKey]}`,
    );
  }
}

for (const key of ['version', 'repository', 'revision']) {
  if (actual.genes[key] !== pins.genes[key]) {
    mismatches.push(
      `genes.${key}: expected ${pins.genes[key]}, got ${actual.genes[key]}`,
    );
  }
}

if (pins.java.required && actual.java.detected === null) {
  mismatches.push('java: required but not available');
}

const report = {
  schemaVersion: 'gamecarry.toolchain@1',
  healthy: mismatches.length === 0,
  pins,
  actual,
  mismatches,
};

process.stdout.write(`${JSON.stringify(report, null, 2)}\n`);

if (process.argv.includes('--check') && mismatches.length > 0) {
  process.exitCode = 1;
}
