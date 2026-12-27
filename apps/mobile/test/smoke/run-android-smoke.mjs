import { spawn } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import {
  androidReleaseBuildArguments,
  isAndroidReady,
  maestroArguments,
  requireSelectedDeviceStillSole,
  selectOnlineDeviceId,
  selectReactNativeArchitecture,
} from './android-device-selection.mjs';

const packageRoot = fileURLToPath(new URL('../../', import.meta.url));
const androidRoot = path.join(packageRoot, 'android');
const releaseApk = path.join(
  androidRoot,
  'app/build/outputs/apk/release/app-release.apk',
);
const flow = path.join(packageRoot, 'test/smoke/mobile-handoff.android.yaml');

function run(command, args, options = {}) {
  return new Promise((resolve, reject) => {
    const child = spawn(command, args, {
      cwd: packageRoot,
      env: process.env,
      stdio: 'inherit',
      ...options,
    });
    child.once('error', reject);
    child.once('exit', (code, signal) => {
      if (code === 0) {
        resolve();
        return;
      }
      reject(
        new Error(
          `${command} stopped with ${signal === null ? `exit ${code}` : signal}`,
        ),
      );
    });
  });
}

function capture(command, args, options = {}) {
  return new Promise((resolve, reject) => {
    const child = spawn(command, args, {
      cwd: packageRoot,
      env: process.env,
      stdio: ['ignore', 'pipe', 'pipe'],
      ...options,
    });
    let stdout = '';
    let stderr = '';
    child.stdout.setEncoding('utf8');
    child.stderr.setEncoding('utf8');
    child.stdout.on('data', (chunk) => {
      stdout += chunk;
    });
    child.stderr.on('data', (chunk) => {
      stderr += chunk;
    });
    child.once('error', reject);
    child.once('exit', (code, signal) => {
      if (code === 0) {
        resolve(stdout);
        return;
      }
      reject(
        new Error(
          `${command} stopped with ${signal === null ? `exit ${code}` : signal}: ${stderr}`,
        ),
      );
    });
  });
}

async function selectDevice() {
  return selectOnlineDeviceId(await capture('adb', ['devices']));
}

const wait = (milliseconds) =>
  new Promise((resolve) => {
    setTimeout(resolve, milliseconds);
  });

async function waitForPackageService(deviceId) {
  const deadline = Date.now() + 120_000;
  do {
    try {
      const bootCompleted = await capture(
        'adb',
        ['-s', deviceId, 'shell', 'getprop', 'sys.boot_completed'],
        { timeout: 5_000 },
      );
      const packageService = await capture(
        'adb',
        ['-s', deviceId, 'shell', 'service', 'check', 'package'],
        { timeout: 5_000 },
      );
      if (isAndroidReady(bootCompleted, packageService)) {
        return;
      }
    } catch {
      // ADB can be online before Android finishes starting its core services.
    }
    await wait(1_000);
  } while (Date.now() < deadline);

  throw new Error(
    `Android device ${deviceId} is online, but its package manager did not become ready within 120 seconds. Wait for Android to finish booting, then retry.`,
  );
}

const deviceId = await selectDevice();
await waitForPackageService(deviceId);
const architecture = selectReactNativeArchitecture(
  await capture(
    'adb',
    ['-s', deviceId, 'shell', 'getprop', 'ro.product.cpu.abi'],
    { timeout: 5_000 },
  ),
);

await run('expo', ['prebuild', '--platform', 'android', '--no-install']);
await run('./gradlew', androidReleaseBuildArguments(architecture), {
  cwd: androidRoot,
  env: { ...process.env, NODE_ENV: 'production' },
});
await run(
  'adb',
  ['-s', deviceId, 'install', '--no-streaming', '-r', releaseApk],
  { timeout: 600_000 },
);
requireSelectedDeviceStillSole(deviceId, await capture('adb', ['devices']));
await run('maestro', maestroArguments(deviceId, flow));
