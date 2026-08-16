import { spawn } from 'node:child_process';
import { existsSync, promises as fs } from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { fileURLToPath } from 'node:url';
import { createGenesDevelopmentSession } from '@genes-ts/tooling/session';
import { createServer } from 'vite';
import { validateTypeScriptCandidate } from './typescript-admission.mjs';
import { notifyVite } from './vite-generation.mjs';
import { developmentContract } from './development-contract.mjs';

const appRoot = path.resolve(
  path.dirname(fileURLToPath(import.meta.url)),
  '..',
);
const projectRoot = path.resolve(appRoot, '../..');
const haxeLibCache = path.join(projectRoot, '.genes/haxe-libraries');
const scope = process.env.GAMECARRY_DEV_SCOPE ?? 'development';
if (!/^[a-z0-9][a-z0-9-]*$/u.test(scope)) {
  throw new Error(
    'GAMECARRY_DEV_SCOPE must be a lowercase portable identifier.',
  );
}
const generatedPrefix = `apps/web-react-proof/.genes/renderer/${scope}/generated`;
const generatedRoot = path.join(projectRoot, generatedPrefix);
const stateDirectory = `apps/web-react-proof/.genes/renderer/${scope}/state`;
const rendererSource = path.resolve(
  process.env.GAMECARRY_RENDERER_SOURCE ?? path.join(appRoot, 'src'),
);
const jsonMode = process.argv.includes('--json');
const configuredPort = process.env.GAMECARRY_DEV_PORT;
const port = configuredPort === undefined ? undefined : Number(configuredPort);
if (
  port !== undefined &&
  (!Number.isInteger(port) || port < 0 || port > 65_535)
) {
  throw new Error(
    'GAMECARRY_DEV_PORT must be an integer from 0 through 65535.',
  );
}
const nativeHaxe =
  process.env.GAMECARRY_HAXE_EXECUTABLE ??
  path.join(
    os.homedir(),
    `haxe/versions/${developmentContract.haxeVersion}`,
    process.platform === 'win32' ? 'haxe.exe' : 'haxe',
  );

function run(command, args, options) {
  return new Promise((resolve, reject) => {
    const child = spawn(command, args, { ...options, stdio: 'inherit' });
    child.once('error', reject);
    child.once('exit', (code, signal) => {
      if (code === 0) resolve();
      else
        reject(
          new Error(`${command} stopped with ${signal ?? `exit ${code}`}`),
        );
    });
  });
}

function readCommand(command, args, options) {
  return new Promise((resolve, reject) => {
    const child = spawn(command, args, {
      ...options,
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    let stdout = '';
    let stderr = '';
    child.stdout.setEncoding('utf8');
    child.stderr.setEncoding('utf8');
    child.stdout.on('data', (value) => (stdout += value));
    child.stderr.on('data', (value) => (stderr += value));
    child.once('error', reject);
    child.once('exit', (code, signal) => {
      if (code === 0) resolve(stdout.trim());
      else {
        reject(
          new Error(
            `${command} stopped with ${signal ?? `exit ${code}`}: ${stderr.trim()}`,
          ),
        );
      }
    });
  });
}

async function ensurePinnedHaxeLibraries() {
  for (const library of developmentContract.haxeLibraries) {
    if (existsSync(path.join(haxeLibCache, library.requiredPath))) continue;
    await run(
      'pnpm',
      [
        'exec',
        'lix',
        '--silent',
        'download',
        library.source,
        'into',
        library.target,
      ],
      {
        cwd: projectRoot,
        env: { ...process.env, HAXE_LIBCACHE: haxeLibCache },
      },
    );
  }
  for (const library of developmentContract.haxeLibraries) {
    if (!existsSync(path.join(haxeLibCache, library.requiredPath))) {
      throw new Error(
        `Lix did not install the pinned renderer input ${library.source}.`,
      );
    }
  }
  if (!existsSync(nativeHaxe)) {
    throw new Error(
      'The native Haxe 4.3.7 executable is missing. Run `pnpm exec lix download haxe 4.3.7` or set GAMECARRY_HAXE_EXECUTABLE.',
    );
  }
  const version = await readCommand(nativeHaxe, ['--version'], {
    cwd: projectRoot,
    env: process.env,
  });
  if (version !== developmentContract.haxeVersion) {
    throw new Error(
      `Development requires native Haxe ${developmentContract.haxeVersion}, but found ${version}.`,
    );
  }
}

function report(record) {
  if (jsonMode) {
    process.stdout.write(`${JSON.stringify(record)}\n`);
    return;
  }
  const event = record.event;
  if (event.kind === 'build-started') {
    console.log(`[genes] building revision ${event.revision}`);
  } else if (event.kind === 'generation-accepted') {
    console.log(`[genes] accepted generation ${event.accepted.generation}`);
  } else if (event.kind === 'failed') {
    console.error(
      `[genes] ${event.failure.phase} failed`,
      event.failure.diagnostic,
    );
  }
}

await ensurePinnedHaxeLibraries();

const session = createGenesDevelopmentSession({
  projectRoot,
  projectIdentity: 'gamecarry/web-react-proof',
  hxml: { allowedRoots: [projectRoot] },
  publicOutputFile: `${generatedPrefix}/index.tsx`,
  stateDirectory,
  resolveInvocation: () => ({
    // The Lix `haxe` shim is ideal for one-shot builds, but it is not the
    // compiler process that DevelopmentSession must own and stop. Use the
    // exact native compiler selected by the pinned .haxerc instead.
    executable: nativeHaxe,
    cwd: appRoot,
    args: ['build.dev.hxml'],
    env: {
      ...process.env,
      GAMECARRY_RENDERER_SOURCE: rendererSource,
      HAXE_LIBCACHE: haxeLibCache,
    },
    ioPolicy: 'haxe-4.3.7-development-js-v1',
    compatibilityFacts: {
      haxe: developmentContract.haxeVersion,
      genes: developmentContract.genesCommit,
      tooling: developmentContract.toolingCommit,
    },
  }),
  validate: async (tree, { signal }) =>
    validateTypeScriptCandidate({
      tree,
      projectRoot,
      tsconfigPath: path.join(appRoot, 'tsconfig.json'),
      presentationOutputRoot: 'apps/web-react-proof/src-gen',
      signal,
    }),
  validatorPolicyFacts: {
    typescript: developmentContract.typescriptVersion,
    config: 'apps/web-react-proof/tsconfig.json',
    strict: true,
  },
});

let server;
let closing;
let firstGeneration = true;
session.subscribe((record) => {
  report(record);
  if (record.event.kind !== 'generation-accepted' || server === undefined)
    return;
  if (firstGeneration) {
    firstGeneration = false;
    return;
  }
  const decision = notifyVite(
    server,
    record.event.accepted,
    projectRoot,
    generatedPrefix,
  );
  if (!jsonMode) console.log(`[vite] ${decision.kind}`);
});

async function close() {
  if (closing !== undefined) return closing;
  closing = Promise.allSettled([server?.close(), session.close()]).then(
    () => undefined,
  );
  return closing;
}

for (const signal of ['SIGINT', 'SIGTERM']) {
  process.once(signal, () => {
    void close().then(() => process.exit(0));
  });
}

try {
  await session.start();
  await session.firstAccepted;
  server = await createServer({
    root: appRoot,
    resolve: {
      alias: [{ find: /^\/src-gen\//u, replacement: `${generatedRoot}/` }],
    },
    server: {
      port,
      strictPort: port !== undefined && port !== 0,
      watch: { ignored: ['**/.genes/**', '**/src-gen/**'] },
    },
    plugins: [
      {
        name: 'gamecarry-accepted-genes-read',
        enforce: 'pre',
        async load(id) {
          const clean = id.split('?', 1)[0];
          const relative = path.relative(projectRoot, clean);
          if (
            !relative.startsWith(
              `${generatedPrefix.split('/').join(path.sep)}${path.sep}`,
            )
          ) {
            return null;
          }
          const lease = await session.acquirePublishedRead();
          try {
            return await fs.readFile(clean, 'utf8');
          } finally {
            lease.release();
          }
        },
      },
    ],
  });
  firstGeneration = false;
  await server.listen();
  if (jsonMode) {
    process.stdout.write(
      `${JSON.stringify({
        protocol: 'gamecarry.renderer-development-event',
        version: 1,
        event: {
          kind: 'vite-ready',
          urls: server.resolvedUrls?.local ?? [],
        },
      })}\n`,
    );
  } else {
    server.printUrls();
  }
} catch (error) {
  await close();
  throw error;
}
