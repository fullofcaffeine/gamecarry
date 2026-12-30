import { spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { closeSync, openSync } from 'node:fs';
import { readFile, writeFile } from 'node:fs/promises';
import net from 'node:net';
import path from 'node:path';

import { isAndroidReady } from './android-device.mjs';
import { imagePackage } from './android-tools.mjs';
import { run, stopGroup, wait } from './process.mjs';

/** The values of the device that Android keeps in `config.ini`. */
function deviceSettings(device) {
  return {
    'abi.type': device.abi,
    'disk.dataPartition.size': `${device.dataMb}M`,
    'hw.cpu.ncore': String(device.cores),
    'hw.lcd.density': String(device.screenDensity),
    'hw.lcd.height': String(device.screenHeight),
    'hw.lcd.width': String(device.screenWidth),
    'hw.ramSize': `${device.memoryMb}M`,
    'image.sysdir.1': `${path.posix.join(...imagePackage(device).split(';'))}/`,
    'tag.id': device.imageTag,
  };
}

function parseIni(text) {
  return Object.fromEntries(
    text
      .split(/\r?\n/u)
      .map((line) => /^([^=]+?)\s*=\s*(.*?)\s*$/u.exec(line))
      .filter((match) => match !== null)
      .map((match) => [match[1], match[2]]),
  );
}

/** Serialize builds per user. The OS releases the port when the owner exits. */
export async function lockDevices(home) {
  const digest = createHash('sha256').update(home).digest();
  const port = 20_000 + (digest.readUInt32BE(0) % 10_000);
  const server = net.createServer((socket) => socket.destroy());
  await new Promise((resolve, reject) => {
    server.once('error', (error) =>
      reject(
        error.code === 'EADDRINUSE'
          ? new Error(
              `Another run of the Android test or another program is using port ${port}. Wait for it to finish and retry.`,
            )
          : error,
      ),
    );
    server.listen({ host: '127.0.0.1', port, exclusive: true }, resolve);
  });
  return () => new Promise((resolve) => server.close(resolve));
}

/** avdmanager receives a new empty AVD home. Refuse any pointer outside it. */
export async function createDevice({ home, name, device, tools, env, signal }) {
  const directory = path.join(home, name + '.avd');
  const configFile = path.join(directory, 'config.ini');
  await run(
    tools.avdmanager,
    [
      ...['create', 'avd', '--name', name],
      ...['--package', imagePackage(device)],
      ...['--device', 'small_phone'],
    ],
    { capture: true, env, signal },
  );

  const pointer = parseIni(
    await readFile(path.join(home, name + '.ini'), 'utf8'),
  );
  if (pointer.path !== directory)
    throw new Error('Unexpected Android virtual device location');
  const settings = {
    ...parseIni(await readFile(configFile, 'utf8')),
    ...deviceSettings(device),
  };
  await writeFile(
    configFile,
    Object.entries(settings)
      .map(([key, value]) => `${key}=${value}\n`)
      .join(''),
  );
}

async function isFree(port) {
  const server = net.createServer();
  return new Promise((resolve) => {
    server.once('error', () => resolve(false));
    server.listen({ host: '127.0.0.1', port, exclusive: true }, () =>
      server.close(() => resolve(true)),
    );
  });
}

/**
 * Finds two free ports. ADB itself searches the ports 5554 to 5585 of this
 * computer and gives the name of an emulator to all that answers there, also to
 * a phone behind a tunnel. The test stays above them.
 */
async function freeConsolePort() {
  for (let port = 5600; port <= 5680; port += 2)
    if ((await isFree(port)) && (await isFree(port + 1))) return port;
  throw new Error('No port from 5600 to 5681 is free for the emulator.');
}

/**
 * Starts the device from a cold start with empty data. Each command of the
 * returned `adb` names this emulator.
 */
export async function startEmulator({
  home,
  name,
  device,
  tools,
  env,
  signal,
}) {
  const lost = new AbortController();
  const session = AbortSignal.any([signal, lost.signal]);
  const port = await freeConsolePort();
  const serial = `emulator-${port}`;
  const childEnv = { ...env, ANDROID_SERIAL: serial };
  const adb = async (args, options) =>
    (
      await run(tools.adb, ['-s', serial, ...args], {
        capture: true,
        env: childEnv,
        // A short command needed more than 15 seconds on a busy computer.
        timeout: 60_000,
        signal: session,
        ...options,
      })
    ).stdout;

  // Start the host server before the emulator announces itself. Do not adopt a live transport.
  const current = await adb(['get-state']).catch(() => '');
  if (current.trim() === 'device')
    throw new Error(serial + ' is already online');
  signal.throwIfAborted();

  const logFile = path.join(home, 'emulator.log');
  const log = openSync(logFile, 'wx');
  let child;
  try {
    child = spawn(
      tools.emulator,
      [
        ...['-avd', name, '-ports', `${port},${port + 1}`],
        ...['-memory', String(device.memoryMb), '-cores', String(device.cores)],
        ...['-wipe-data', '-no-snapshot', '-no-window', '-no-audio'],
        ...['-no-boot-anim', '-no-metrics', '-gpu', 'swiftshader_indirect'],
        ...['-camera-back', 'none', '-camera-front', 'none'],
      ],
      { detached: true, env: childEnv, stdio: ['ignore', log, log] },
    );
  } finally {
    closeSync(log);
  }
  const ended = new Promise((resolve) => {
    child.once('error', resolve);
    child.once('exit', resolve);
  });
  let running = true;
  ended.then(() => {
    running = false;
    lost.abort(new Error('The test emulator stopped unexpectedly.'));
  });
  if (child.pid === undefined)
    throw new Error(`The emulator did not start: ${(await ended).message}`);

  /** Both the console port and the ADB port must lead to the device of this run. */
  async function isOwn() {
    if (!running) return false;
    const names = await Promise.all([
      adb(['emu', 'avd', 'name']),
      adb(['shell', 'getprop', 'ro.boot.qemu.avd_name']),
    ]);
    return (
      running && names.every((text) => text.split(/\r?\n/u)[0].trim() === name)
    );
  }

  async function requireOwn() {
    if (!(await isOwn()))
      throw new Error(
        `${serial} is not the emulator ${name} of this run. The test stops and does not use it.`,
      );
  }

  async function waitUntilReady() {
    // A cold start with empty data on a busy computer needs some minutes.
    const deadline = Date.now() + 600_000;
    while (true) {
      if (Date.now() >= deadline)
        throw new Error('Android did not become ready in 600 seconds.');
      signal.throwIfAborted();
      if (!running)
        throw new Error(
          `The emulator stopped during its start.\n${(await readFile(logFile, 'utf8')).split('\n').slice(-15).join('\n')}`,
        );
      try {
        const answers = [
          await adb(['shell', 'getprop', 'sys.boot_completed']),
          await adb(['shell', 'service', 'check', 'package']),
        ];
        if (isAndroidReady(...answers)) break;
      } catch {
        // ADB answers before Android finishes the start of its services.
      }
      await wait(1_000);
    }
    await requireOwn();
    const abi = (await adb(['shell', 'getprop', 'ro.product.cpu.abi'])).trim();
    if (abi !== device.abi) throw new Error('Unexpected emulator ABI ' + abi);
  }

  // Stop the child we spawned, never an emulator discovered on a port.
  async function stop() {
    if (!running) return;
    await new Promise((resolve, reject) => {
      const force = stopGroup(child, 15_000, reject);
      ended.then(() => {
        clearTimeout(force);
        resolve();
      });
    });
  }
  return {
    serial,
    signal: session,
    adbPort: port + 1,
    env: childEnv,
    adb,
    requireOwn,
    waitUntilReady,
    stop,
  };
}
