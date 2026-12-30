import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import test from 'node:test';

import {
  androidBuildCommand,
  androidReleaseBuildArguments,
  isAndroidReady,
  isPackageServiceReady,
  parseAndroidDevice,
  selectReactNativeArchitecture,
} from './smoke/android-device.mjs';

const reference = await readFile(
  new URL('./smoke/android-device.json', import.meta.url),
  'utf8',
);

test('the reference Android SDK and emulator settings form a closed record', () => {
  parseAndroidDevice(reference);
});

test('the Android reference rejects ambiguous and unsupported settings', () => {
  const duplicate = reference.replace(
    '"device":',
    '"device": {},\n  "device":',
  );
  assert.throws(() => parseAndroidDevice(duplicate));
  for (const change of [
    (config) => {
      config.extra = true;
    },
    ({ device }) => {
      device.screenWidth = 0;
    },
    ({ device }) => {
      device.screenHeight = 1.5;
    },
    ({ device }) => {
      device.screenDensity = '320';
    },
    ({ device }) => {
      device.dataMb = Number.MAX_SAFE_INTEGER + 1;
    },
    ({ device }) => {
      device.abi = 'unsupported';
    },
    ({ device }) => {
      device.typo = 1;
    },
    ({ tools }) => {
      delete tools.maestro;
    },
    ({ tools }) => {
      tools.maestro = 'latest';
    },
  ]) {
    const config = JSON.parse(reference);
    change(config);
    assert.throws(() =>
      parseAndroidDevice(`${JSON.stringify(config, null, 2)}\n`),
    );
  }
});

test('requires completed boot and package-manager readiness', () => {
  assert.equal(isPackageServiceReady('Service package: found\n'), true);
  assert.equal(isPackageServiceReady('Service package: not found\n'), false);
  assert.equal(isPackageServiceReady(''), false);
  assert.equal(isAndroidReady('1\n', 'Service package: found\n'), true);
  assert.equal(isAndroidReady('', 'Service package: found\n'), false);
  assert.equal(isAndroidReady('1\n', 'Service package: not found\n'), false);
});

test('narrows the device ABI before passing it to Gradle', () => {
  assert.equal(selectReactNativeArchitecture('arm64-v8a\n'), 'arm64-v8a');
  assert.equal(selectReactNativeArchitecture('x86_64\n'), 'x86_64');
  assert.throws(
    () => selectReactNativeArchitecture('arm64-v8a,malformed'),
    /does not support the reported device ABI/u,
  );
  assert.throws(
    () => selectReactNativeArchitecture(''),
    /reported device ABI: empty/u,
  );
});

test('lower only build priority with the tools present on the host', () => {
  const args = ['pnpm', 'build:haxe'];
  assert.deepEqual(
    androidBuildCommand(args, 'darwin', () => true),
    ['/usr/sbin/taskpolicy', '-b', '/usr/bin/nice', '-n', '10', ...args],
  );
  assert.deepEqual(
    androidBuildCommand(args, 'linux', () => true),
    ['/usr/bin/nice', '-n', '10', ...args],
  );
  assert.deepEqual(
    androidBuildCommand(args, 'darwin', (path) => path.endsWith('/nice')),
    ['/usr/bin/nice', '-n', '10', ...args],
  );
  assert.deepEqual(
    androidBuildCommand(args, 'darwin', () => false),
    args,
  );
  assert.deepEqual(
    androidBuildCommand(args, 'win32', () => false),
    args,
  );
});

test('bounds the one-use Android release build', () => {
  assert.deepEqual(androidReleaseBuildArguments('arm64-v8a'), [
    '--no-daemon',
    '--max-workers=2',
    '-Dorg.gradle.jvmargs=-Xmx3072m -XX:MaxMetaspaceSize=1024m',
    '-Pkotlin.compiler.execution.strategy=in-process',
    '-PreactNativeArchitectures=arm64-v8a',
    'app:assembleRelease',
  ]);
});
