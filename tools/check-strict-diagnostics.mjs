import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const fixture = fileURLToPath(
  new URL('../fixtures/genes/tink-cli/', import.meta.url),
);
const tsc = fileURLToPath(
  new URL('../node_modules/typescript/bin/tsc', import.meta.url),
);

function run(command, args, cwd) {
  return spawnSync(command, args, {
    cwd,
    encoding: 'utf8',
    stdio: ['ignore', 'pipe', 'pipe'],
  });
}

const haxe = run('haxe', ['build.hxml'], fixture);
if (haxe.status !== 0) {
  process.stderr.write(haxe.stdout);
  process.stderr.write(haxe.stderr);
  process.exit(haxe.status ?? 1);
}

const typescript = run(
  process.execPath,
  [tsc, '-p', 'tsconfig.json', '--pretty', 'false'],
  fixture,
);
const output = `${typescript.stdout}${typescript.stderr}`;

const actual = Array.from(
  output.matchAll(/^(.+)\(\d+,\d+\): error (TS\d+):/gm),
  ([, path, code]) => ({
    path: path.replaceAll('\\', '/'),
    code,
  }),
);

try {
  assert.deepEqual(actual, []);
  assert.equal(typescript.status, 0, 'The strict fixture did not type-check.');
} catch (error) {
  process.stderr.write(output);
  throw error;
}

process.stdout.write(
  'Verified clean strict TypeScript under the pinned toolchain.\n',
);
