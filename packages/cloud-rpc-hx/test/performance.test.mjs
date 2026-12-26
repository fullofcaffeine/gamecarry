import assert from 'node:assert/strict';
import {
  cp,
  mkdtemp,
  mkdir,
  readFile,
  realpath,
  rm,
  writeFile,
} from 'node:fs/promises';
import path from 'node:path';
import { performance } from 'node:perf_hooks';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

import { compareCompileTimes } from './compile-time-gate.mjs';

const packageRoot = fileURLToPath(new URL('../', import.meta.url));
const repositoryRoot = path.resolve(packageRoot, '../..');
const haxeExecutable = path.join(repositoryRoot, 'node_modules/.bin/haxe');
const typeScriptExecutable = path.join(packageRoot, 'node_modules/.bin/tsc');
const worker = fileURLToPath(
  new URL('./performance-worker.mjs', import.meta.url),
);

function child(command, args, cwd = packageRoot) {
  return new Promise((resolve, reject) => {
    const process = spawn(command, args, {
      cwd,
      env: processEnv(),
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    let stdout = '';
    let stderr = '';
    process.stdout.on('data', (chunk) => (stdout += chunk));
    process.stderr.on('data', (chunk) => (stderr += chunk));
    process.once('error', reject);
    process.once('exit', (code, signal) => {
      if (code === 0) resolve({ stdout, stderr });
      else {
        reject(
          new Error(
            `${command} failed with ${signal ?? code}: ${stdout}${stderr}`,
          ),
        );
      }
    });
  });
}

/**
 * Runs one build step and returns the time on the clock and the processor time
 * of the step and its child processes. Node does not report the second value
 * for child processes, so the `time` keyword of Bash measures it.
 */
async function measuredChild(command, args) {
  const started = performance.now();
  const { stderr } = await child('bash', [
    '-c',
    'TIMEFORMAT="processor-seconds %3U %3S"; time "$@"',
    'measure',
    command,
    ...args,
  ]);
  const elapsedMs = performance.now() - started;
  const seconds = /^processor-seconds (\d+\.\d+) (\d+\.\d+)$/mu.exec(stderr);
  assert.ok(seconds, `no processor time in: ${stderr}`);
  return {
    elapsedMs,
    processorMs: (Number(seconds[1]) + Number(seconds[2])) * 1000,
  };
}

function processEnv() {
  const environment = { ...process.env, LC_ALL: 'C' };
  delete environment.NODE_OPTIONS;
  return environment;
}

function median(values) {
  const sorted = [...values].sort((left, right) => left - right);
  const middle = Math.floor(sorted.length / 2);
  const value = sorted[middle];
  if (value === undefined) throw new Error('measurement sample is empty');
  return value;
}

async function runtimeSample(mode) {
  const result = await child(process.execPath, ['--expose-gc', worker, mode]);
  return JSON.parse(result.stdout);
}

const runtime = { generated: [], handwritten: [] };
for (let repetition = 0; repetition < 3; repetition += 1) {
  runtime.handwritten.push(await runtimeSample('handwritten'));
  runtime.generated.push(await runtimeSample('generated'));
}

const generatedP95 = median(runtime.generated.map((sample) => sample.p95Ms));
const handwrittenP95 = median(
  runtime.handwritten.map((sample) => sample.p95Ms),
);
const p95Allowance = Math.max(handwrittenP95 * 0.1, 0.5);
assert.ok(
  generatedP95 - handwrittenP95 <= p95Allowance,
  `generated p95 ${generatedP95} ms exceeded handwritten ${handwrittenP95} ms plus ${p95Allowance} ms`,
);

const generatedHeap = median(
  runtime.generated.map((sample) => sample.retainedHeapBytes),
);
const handwrittenHeap = median(
  runtime.handwritten.map((sample) => sample.retainedHeapBytes),
);
const heapAllowance = Math.max(handwrittenHeap * 0.1, 2 * 1024 * 1024);
assert.ok(
  generatedHeap - handwrittenHeap <= heapAllowance,
  `generated retained heap ${generatedHeap} exceeded handwritten ${handwrittenHeap} plus ${heapAllowance}`,
);

const temporaryRoot = await realpath(
  await mkdtemp(path.join(packageRoot, '.rpc-performance-')),
);
try {
  const baselineSource = path.join(temporaryRoot, 'baseline-src');
  await cp(path.join(packageRoot, 'src'), baselineSource, { recursive: true });
  const baselineFactory = path.join(
    baselineSource,
    'gamecarry/cloud/rpc/server/GameCarryRouterFactory.hx',
  );
  const factorySource = await readFile(baselineFactory, 'utf8');
  const projectionStart = factorySource.indexOf('  final contextBuilder:');
  const projectionEnd = factorySource.indexOf(
    '\n}\n\n/** Builds the three access forms',
    projectionStart,
  );
  assert.notEqual(
    projectionStart,
    -1,
    'compile baseline could not find the router projection start',
  );
  assert.notEqual(
    projectionEnd,
    -1,
    'compile baseline could not find the router projection end',
  );
  await writeFile(
    baselineFactory,
    `${factorySource.slice(0, projectionStart)}  throw "The performance baseline omits router assembly.";${factorySource.slice(projectionEnd)}`,
  );

  async function compile(sourceRoot, name) {
    const outputRoot = path.join(temporaryRoot, name);
    await mkdir(outputRoot, { recursive: true });
    const args = [
      '-lib',
      'genes-ts',
      '-lib',
      'tink_core',
      '-cp',
      sourceRoot,
      '-cp',
      path.join(repositoryRoot, 'packages/contracts-hx/src'),
      '-cp',
      path.join(repositoryRoot, 'packages/cloud-auth-hx/src'),
      '-cp',
      path.join(repositoryRoot, 'packages/cloud-service-hx/src'),
      '--macro',
      "include('gamecarry.cloud.rpc')",
      '--macro',
      "include('gamecarry.auth.adapter.rpc')",
      '-js',
      path.join(outputRoot, 'index.ts'),
      '-D',
      'genes.ts',
      '-dce',
      'full',
      '-debug',
    ];
    const typeScriptConfig = path.join(outputRoot, 'tsconfig.json');
    await writeFile(
      typeScriptConfig,
      `${JSON.stringify({
        compilerOptions: {
          target: 'ES2022',
          module: 'NodeNext',
          moduleResolution: 'NodeNext',
          strict: true,
          noEmit: true,
          skipLibCheck: false,
          noUncheckedIndexedAccess: true,
          exactOptionalPropertyTypes: true,
        },
        include: ['**/*.ts'],
      })}\n`,
    );
    const haxe = await measuredChild(haxeExecutable, args);
    const typeScript = await measuredChild(typeScriptExecutable, [
      '--project',
      typeScriptConfig,
    ]);
    return {
      elapsedMs: Math.round(haxe.elapsedMs + typeScript.elapsedMs),
      processorMs: Math.round(haxe.processorMs + typeScript.processorMs),
    };
  }

  // The first build also fills the file cache of the computer. Do not measure it.
  await compile(baselineSource, 'warm-up');

  const compiles = { generated: [], baseline: [] };
  for (let repetition = 0; repetition < 5; repetition += 1) {
    const baseline = () =>
      compile(baselineSource, `baseline-${repetition}`).then((sample) =>
        compiles.baseline.push(sample),
      );
    const generated = () =>
      compile(path.join(packageRoot, 'src'), `generated-${repetition}`).then(
        (sample) => compiles.generated.push(sample),
      );
    if (repetition % 2 === 0) {
      await baseline();
      await generated();
    } else {
      await generated();
      await baseline();
    }
  }
  const {
    generatedMs: generatedCompileMs,
    baselineMs: baselineCompileMs,
    withinLimit,
  } = compareCompileTimes({
    generated: compiles.generated.map((sample) => sample.processorMs),
    baseline: compiles.baseline.map((sample) => sample.processorMs),
  });
  const compileReport = JSON.stringify(compiles);
  assert.ok(
    withinLimit,
    `least processor time with the router, ${generatedCompileMs} ms, exceeded the least without it, ${baselineCompileMs} ms, by more than 15%: ${compileReport}`,
  );

  process.stdout.write(
    `${JSON.stringify({
      schemaVersion: 'gamecarry.rpc-performance@2',
      warmP95Ms: { generated: generatedP95, handwritten: handwrittenP95 },
      retainedHeapBytes: {
        generated: generatedHeap,
        handwritten: handwrittenHeap,
      },
      coldCompileProcessorMs: {
        generated: generatedCompileMs,
        withoutRouterProjection: baselineCompileMs,
        samples: compiles,
      },
    })}\n`,
  );
} finally {
  await rm(temporaryRoot, { recursive: true, force: true });
}
