import { execFileSync } from 'node:child_process';
import { chmod, copyFile, mkdir, readFile, rm } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { haxeCommand } from '../../../tools/haxe-command.mjs';

const packageRoot = fileURLToPath(new URL('../', import.meta.url));
const repositoryRoot = fileURLToPath(new URL('../../../', import.meta.url));
const targetDirectory = path.join(packageRoot, '.cargo-target');
const cargoHome = path.join(packageRoot, '.cargo-home');
const distributionDirectory = path.join(packageRoot, 'dist');
const executableName =
  process.platform === 'win32'
    ? 'contained-tree-helper.exe'
    : 'contained-tree-helper';

const pins = JSON.parse(
  await readFile(path.join(repositoryRoot, 'config/toolchain.json'), 'utf8'),
);

function versionFacts(command, args) {
  const output = execFileSync(command, args, {
    cwd: packageRoot,
    encoding: 'utf8',
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  return {
    release: output.match(/^release: ([^\n]+)$/m)?.[1] ?? 'unresolved',
    commit: output.match(/^commit-hash: ([0-9a-f]+)$/m)?.[1] ?? 'unresolved',
  };
}

const rust = versionFacts('rustc', ['-vV']);
const cargo = versionFacts('cargo', ['-Vv']);
const mismatches = [
  ['rustc release', pins.rust.release, rust.release],
  ['rustc commit', pins.rust.commit, rust.commit],
  ['Cargo release', pins.rust.cargoRelease, cargo.release],
  ['Cargo commit', pins.rust.cargoCommit, cargo.commit],
].filter(([, expected, actual]) => expected !== actual);

if (mismatches.length > 0) {
  throw new Error(
    `The native helper requires the reviewed Rust toolchain:\n${mismatches
      .map(
        ([label, expected, actual]) =>
          `- ${label}: expected ${expected}, got ${actual}`,
      )
      .join('\n')}`,
  );
}

execFileSync(...haxeCommand(['compile.hxml']), {
  cwd: packageRoot,
  stdio: 'inherit',
});

// haxe.rust owns the generated program. rustfmt only applies Rust's canonical
// layout; it does not repair or reinterpret generated behavior.
execFileSync('cargo', ['fmt', '--manifest-path', 'Cargo.toml'], {
  cwd: packageRoot,
  stdio: 'inherit',
});

execFileSync(
  'cargo',
  ['build', '--locked', '--release', '--target-dir', targetDirectory],
  {
    cwd: packageRoot,
    env: {
      ...Object.fromEntries(
        Object.entries(process.env).filter(
          ([name]) =>
            name !== 'RUSTFLAGS' &&
            name !== 'RUSTC_WRAPPER' &&
            name !== 'RUSTC_WORKSPACE_WRAPPER' &&
            name !== 'CARGO_BUILD_TARGET' &&
            !name.startsWith('CARGO_PROFILE_') &&
            !name.startsWith('CARGO_TARGET_'),
        ),
      ),
      CARGO_HOME: cargoHome,
      CARGO_INCREMENTAL: '0',
      SOURCE_DATE_EPOCH: '0',
      CARGO_ENCODED_RUSTFLAGS: `--remap-path-prefix=${packageRoot}=.`,
    },
    stdio: 'inherit',
  },
);

await rm(distributionDirectory, { force: true, recursive: true });
await mkdir(distributionDirectory, { recursive: true });
await copyFile(
  path.join(targetDirectory, 'release', executableName),
  path.join(distributionDirectory, executableName),
);
if (process.platform !== 'win32') {
  await chmod(path.join(distributionDirectory, executableName), 0o755);
}
