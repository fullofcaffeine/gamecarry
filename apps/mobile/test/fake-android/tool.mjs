#!/usr/bin/env node
/**
 * Has the place of each program that the Android test starts. The name of the
 * link decides which one. It writes each call into one log and starts nothing.
 *
 * The files in FAKE_STATE decide what goes wrong, and the running emulators are
 * files there too, because each call is its own process.
 */
import {
  appendFileSync,
  existsSync,
  mkdirSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from 'node:fs';
import path from 'node:path';

const tool = path.basename(process.argv[1]);
const args = process.argv.slice(2);
const state = process.env.FAKE_STATE;
const stateFile = (name) => path.join(state, name);
const setting = (name) =>
  existsSync(stateFile(name)) ? readFileSync(stateFile(name), 'utf8') : null;
const option = (name) => args[args.indexOf(name) + 1];
const hang = () => setInterval(() => {}, 1_000);

appendFileSync(
  stateFile('log'),
  `${JSON.stringify({ tool, args, serial: process.env.ANDROID_SERIAL ?? null, pid: process.pid })}\n`,
);

const tools = {
  java: () => process.stderr.write('openjdk version "17.0.20.1" 2026-08-18\n'),
  maestro() {
    if (args[0] === '--version' && setting('version-fails'))
      process.exitCode = 1;
    else if (args[0] === '--version') process.stdout.write('2.1.0\n');
    else if (setting('maestro-loses-device')) {
      writeFileSync(stateFile('stop-virtual-device'), 'yes');
      hang();
    } else if (setting('maestro-hangs')) hang();
    else if (setting('maestro-fails')) process.exitCode = 1;
  },
  pnpm() {},
  expo() {
    // The test starts `./gradlew` in the folder that this command makes.
    mkdirSync('android', { recursive: true });
    writeFileSync('android/gradlew', '#!/bin/sh\nexec "$FAKE_GRADLE" "$@"\n', {
      mode: 0o755,
    });
  },
  gradle() {},
  avdmanager() {
    const home = process.env.ANDROID_AVD_HOME;
    const name = option('--name');
    const directory = path.join(home, `${name}.avd`);
    writeFileSync(path.join(home, `${name}.ini`), `path=${directory}\n`);
    if (setting('avdmanager-hangs')) return hang();
    mkdirSync(directory);
    writeFileSync(
      path.join(directory, 'config.ini'),
      'hw.ramSize=1536M\nhw.gpu.enabled=no\n',
    );
  },
  emulator() {
    if (setting('emulator-fails')) {
      process.stdout.write('FATAL | invented reason\n');
      process.exitCode = 1;
      return;
    }
    const name = option('-avd');
    const serial = `emulator-${option('-ports').split(',')[0]}`;
    writeFileSync(
      stateFile(serial),
      JSON.stringify({ name, pid: process.pid }),
    );
    // The real emulator writes the whole file again in its own spelling.
    const config = path.join(
      process.env.ANDROID_AVD_HOME,
      `${name}.avd`,
      'config.ini',
    );
    writeFileSync(
      config,
      readFileSync(config, 'utf8')
        .replace('dataPartition.size=6144M', 'dataPartition.size = 6442450944')
        .replaceAll(/^(\S+?)=/gmu, '$1 = '),
    );
    if (setting('maestro-loses-device'))
      setInterval(() => {
        if (setting('stop-virtual-device')) process.exit(1);
      }, 50);
    process.on('SIGTERM', () => {
      rmSync(stateFile(serial), { force: true });
      process.exit(0);
    });
    hang();
  },
  adb() {
    const named = args[0] === '-s';
    const serial = named ? args[1] : process.env.ANDROID_SERIAL;
    const command = args.slice(named ? 2 : 0).join(' ');
    if (command === 'devices' || command === 'devices -l') {
      process.stdout.write(
        `List of devices attached\n${readFileSync(stateFile('devices'), 'utf8')}`,
      );
      return;
    }
    if (command === 'get-state' && setting('already-online')) {
      process.stdout.write('device');
      return;
    }
    const running = serial && setting(serial);
    if (!running) {
      process.stderr.write(`error: device '${serial}' not found\n`);
      process.exitCode = 1;
      return;
    }
    const { name } = JSON.parse(running);
    const answers = {
      'emu avd name': `${setting('console-name') ?? name}\r\nOK\r\n`,
      'shell getprop ro.boot.qemu.avd_name': `${setting('adb-name') ?? name}\n`,
      'shell getprop ro.product.cpu.abi':
        setting('wrong-abi') ??
        (process.arch === 'x64' ? 'x86_64' : 'arm64-v8a'),
      'shell getprop sys.boot_completed': '1\n',
      'shell service check package': 'Service package: found\n',
    };
    if (command === 'emu kill') throw new Error('Unexpected stop by port');
    if (args.includes('install') && setting('install-changes-device'))
      writeFileSync(stateFile('adb-name'), 'Somebody_Else');
    process.stdout.write(answers[command] ?? 'Success\n');
  },
};
tools[tool]();
