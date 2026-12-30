import { existsSync } from 'node:fs';
import { readFile, mkdtemp, realpath, rm, writeFile } from 'node:fs/promises';
import { homedir, tmpdir } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import {
  createDevice,
  lockDevices,
  startEmulator,
} from './android-emulator.mjs';
import {
  androidBuildCommand,
  parseAndroidDevice,
  androidReleaseBuildArguments,
} from './android-device.mjs';
import { findTools } from './android-tools.mjs';
import { run } from './process.mjs';
import { WORLD_FILES } from '../../../cli/test/world-fixture.mjs';
import { makeZip } from '../zip-fixture.mjs';

const packageRoot = fileURLToPath(new URL('../../', import.meta.url));
const androidRoot = path.join(packageRoot, 'android');
const releaseApk = path.join(
  androidRoot,
  'app/build/outputs/apk/release/app-release.apk',
);
const flow = path.join(packageRoot, 'test/smoke/mobile-handoff.android.yaml');

const say = (text) => process.stdout.write(`android-smoke: ${text}\n`);
const readJson = async (file) =>
  JSON.parse(await readFile(path.join(packageRoot, file), 'utf8'));

/** Does one step and prints its time. */
async function timed(name, work) {
  const start = Date.now();
  const result = await work();
  say(`${name}: ${((Date.now() - start) / 1000).toFixed(1)} s`);
  return result;
}

/**
 * The tools of the test see one device folder and the ADB server of this
 * computer. They do not see a device that the shell selected.
 */
function toolEnvironment(home) {
  const env = {
    ...process.env,
    ANDROID_AVD_HOME: home,
    MAESTRO_CLI_NO_ANALYTICS: '1',
    // The normal limit is 15 seconds. That is too short for the first start of
    // Android with empty data on a busy computer.
    MAESTRO_DRIVER_STARTUP_TIMEOUT: '180000',
    MAESTRO_CLI_ANALYSIS_NOTIFICATION_DISABLED: 'true',
  };
  for (const name of [
    'ANDROID_SERIAL',
    'ANDROID_LOG_TAGS',
    'ANDROID_ADB_SERVER_PORT',
    'ANDROID_EMULATOR_HOME',
    'ADB_LOCAL_TRANSPORT_MAX_PORT',
    'ADB_SERVER_SOCKET',
    'ANDROID_ADB_SERVER_ADDRESS',
  ])
    delete env[name];
  return env;
}

/** Builds one bounded release application without a Gradle daemon that stays. */
async function buildApplication(architecture, env, signal) {
  const options = { cwd: packageRoot, env, signal };
  const build = (args, settings = options) => {
    const [program, ...parameters] = androidBuildCommand(
      args,
      process.platform,
      existsSync,
    );
    return run(program, parameters, settings);
  };
  await build(['pnpm', 'build:dependencies']);
  await build(['pnpm', 'build:haxe']);
  await build(['expo', 'prebuild', '--platform', 'android', '--no-install']);
  await build(['./gradlew', ...androidReleaseBuildArguments(architecture)], {
    ...options,
    cwd: androidRoot,
    env: { ...env, NODE_ENV: 'production' },
  });
}

async function testApplication(emulator, androidPackage) {
  await timed('boot', emulator.waitUntilReady);
  // The flow needs no network. With one, Google updates its applications.
  await emulator.requireOwn();
  await emulator.adb(['shell', 'cmd connectivity airplane-mode enable']);

  await emulator.requireOwn();
  await timed('install', () =>
    emulator.adb(['install', '--no-streaming', '-r', releaseApk], {
      timeout: 600_000,
    }),
  );

  // The picker, Expo storage and Kotlin codec all see the same invented
  // world as the desktop and phone contract tests. Never copy a user file.
  const name = 'Orchard.mcworld';
  const source = path.join(emulator.env.ANDROID_AVD_HOME, name);
  const target = '/sdcard/Download/' + name;
  await writeFile(
    source,
    makeZip(
      Object.entries(WORLD_FILES).map(([name, content]) => ({ name, content })),
    ),
    { flag: 'wx' },
  );
  await emulator.requireOwn();
  await emulator.adb(['push', source, target]);
  await emulator.requireOwn();
  await emulator.adb([
    'shell',
    'am',
    'broadcast',
    '-a',
    'android.intent.action.MEDIA_SCANNER_SCAN_FILE',
    '-d',
    'file://' + target,
  ]);

  // Address the emulator directly. Maestro must never select another device.
  await emulator.requireOwn();
  await timed('flow', () =>
    run(
      'maestro',
      [
        '--host=127.0.0.1',
        `--port=${emulator.adbPort}`,
        `--device=127.0.0.1:${emulator.adbPort}`,
        'test',
        '-e',
        `APP_ID=${androidPackage}`,
        flow,
      ],
      {
        cwd: packageRoot,
        env: emulator.env,
        signal: emulator.signal,
        timeout: 900_000,
      },
    ),
  );
}

async function smoke(home, signal) {
  const description = parseAndroidDevice(
    await readFile(
      path.join(packageRoot, 'test/smoke/android-device.json'),
      'utf8',
    ),
  );
  const { device } = description;
  const androidPackage = (await readJson('app.json')).expo.android.package;
  const env = toolEnvironment(home);
  const tools = await findTools(description, env, signal);
  env.ANDROID_HOME = tools.sdk;
  env.ANDROID_SDK_ROOT = tools.sdk;
  say('tools: ' + tools.summary);

  // Serialize shared build outputs. Each machine's normal AVDs stay outside the test.
  const unlock = await lockDevices(homedir());
  try {
    const name = path.basename(home);
    const config = { home, name, device, tools, env, signal };
    await timed('device', () => createDevice(config));
    await timed('build', () => buildApplication(device.abi, env, signal));
    const emulator = await startEmulator(config);
    try {
      say('started ' + emulator.serial);
      await testApplication(emulator, androidPackage);
    } finally {
      await timed('stop', emulator.stop);
    }
  } finally {
    await unlock();
  }
}

const stopRequest = new AbortController();
function cancel(code) {
  process.exitCode ||= code;
  stopRequest.abort();
}
const disconnected = () => cancel(1);
process.once('disconnect', disconnected);
if (!process.connected) cancel(1);
for (const [name, code] of [
  ['SIGHUP', 129],
  ['SIGINT', 130],
  ['SIGTERM', 143],
])
  process.on(name, () => cancel(code));

try {
  const home = await realpath(await mkdtemp(path.join(tmpdir(), 'gc-smoke-')));
  try {
    await smoke(home, stopRequest.signal);
  } finally {
    await rm(home, { recursive: true, force: true });
  }
  stopRequest.signal.throwIfAborted();
  say('passed');
} catch (error) {
  process.stderr.write(
    `android-smoke: ${stopRequest.signal.aborted ? 'stopped on request' : error.message}\n`,
  );
  process.exitCode ||= error.exitCode ?? 1;
} finally {
  process.off('disconnect', disconnected);
  if (process.connected) process.disconnect();
}
