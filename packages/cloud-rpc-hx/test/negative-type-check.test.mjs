import assert from 'node:assert/strict';
import { mkdtemp, realpath, rm } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const packageRoot = fileURLToPath(new URL('../', import.meta.url));
const sourceRoot = path.join(packageRoot, 'src');
const negativeRoot = path.join(packageRoot, 'test', 'negative');
const tempRoot = await realpath(
  await mkdtemp(path.join(os.tmpdir(), 'gamecarry-rpc-negative-')),
);

async function compile(main, name) {
  const output = path.join(tempRoot, `${name}.ts`);
  const child = spawn(
    'haxe',
    [
      '-lib',
      'genes-ts',
      '-cp',
      sourceRoot,
      '-cp',
      path.join(packageRoot, '../contracts-hx/src'),
      '-cp',
      path.join(packageRoot, '../cloud-auth-hx/src'),
      '-cp',
      negativeRoot,
      '--main',
      main,
      '-js',
      output,
      '-D',
      'genes.ts',
    ],
    { cwd: packageRoot, stdio: ['ignore', 'pipe', 'pipe'] },
  );
  let diagnostic = '';
  child.stdout.on('data', (chunk) => (diagnostic += chunk));
  child.stderr.on('data', (chunk) => (diagnostic += chunk));
  const code = await new Promise((resolve) => child.once('exit', resolve));
  assert.notEqual(code, 0, `${name} unexpectedly type-checked`);
  assert.notEqual(diagnostic.trim(), '', `${name} failed without a diagnostic`);
}

try {
  await compile('negative.WrongOutput', 'wrong-output');
  await compile('negative.WrongMiddlewareContext', 'wrong-middleware-context');
  await compile('negative.UncheckedClientResult', 'unchecked-client-result');
  await compile('negative.WrongGameCarryHandler', 'wrong-gamecarry-handler');
  await compile('negative.WrongAccessContext', 'wrong-access-context');
  await compile('negative.PublicContextPrincipal', 'public-context-principal');
  await compile('negative.WrongAccessPermission', 'wrong-access-permission');
  await compile('negative.WrongTypedClientInput', 'wrong-typed-client-input');
  await compile(
    'negative.UncheckedTypedClientOutcome',
    'unchecked-typed-client-outcome',
  );
} finally {
  await rm(tempRoot, { recursive: true, force: true });
}

console.log(
  'Haxe rejects wrong product output, access, permissions, client input, and unchecked outcomes',
);
