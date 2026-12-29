import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import test from 'node:test';
import { parseCanonicalJson } from '../../../tools/cafetera-contract/source.mjs';

import {
  androidReleaseBuildArguments,
  isAndroidReady,
  isPackageServiceReady,
  maestroArguments,
  requireSelectedDeviceStillSole,
  selectOnlineDeviceId,
  selectReactNativeArchitecture,
} from './smoke/android-device-selection.mjs';

const reference = await readFile(
  new URL('./smoke/android-device.json', import.meta.url),
  'utf8',
);

function checkReference(source) {
  const config = parseCanonicalJson(source);
  assert.deepEqual(Object.keys(config), ['device', 'tools']);
  const { device, tools } = config;
  const numbers = [
    'apiLevel',
    'imageRevision',
    'memoryMb',
    'cores',
    'dataMb',
    'screenWidth',
    'screenHeight',
    'screenDensity',
  ];
  assert.deepEqual(
    Object.keys(device).sort(),
    [...numbers, 'imageTag', 'abi'].sort(),
  );
  for (const name of numbers) {
    assert.ok(Number.isSafeInteger(device[name]) && device[name] > 0, name);
  }
  assert.match(device.imageTag, /^[a-z0-9_]+$/u);
  assert.equal(selectReactNativeArchitecture(device.abi), device.abi);
  assert.deepEqual(Object.keys(tools).sort(), [
    'android-command-line-tools',
    'android-emulator',
    'android-platform-tools',
    'java-temurin',
    'maestro',
  ]);
  for (const version of Object.values(tools))
    assert.match(version, /^\d+(?:\.\d+)+$/u);
}

test('the reference Android SDK and emulator settings form a closed record', () => {
  checkReference(reference);
});

test('the Android reference rejects ambiguous and unsupported settings', () => {
  const duplicate = reference.replace(
    '"device":',
    '"device": {},\n  "device":',
  );
  assert.throws(() => checkReference(duplicate));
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
    assert.throws(() => checkReference(`${JSON.stringify(config, null, 2)}\n`));
  }
});

const mixedDevices = `List of devices attached
emulator-5554\tdevice product:sdk_gphone64_arm64
emulator-5566\toffline
physical-device\tdevice usb:1-2
`;
const twoEmulators =
  'List of devices attached\nemulator-5554\tdevice\nemulator-5556\tdevice\n';

test('ignores stale ADB transports and selects the only online emulator', () => {
  assert.equal(
    selectOnlineDeviceId(
      'List of devices attached\nemulator-5554\tdevice\nemulator-5566\toffline\n',
    ),
    'emulator-5554',
  );
});

test('never selects a phone, alone or next to an emulator', () => {
  for (const phone of [
    'R5CT1234ABC',
    '192.168.1.20:5555',
    'adb-R5CT1234ABC-x1y2z3._adb-tls-connect._tcp',
    'emulator-5554.example',
  ])
    assert.throws(
      () =>
        selectOnlineDeviceId(`List of devices attached\n${phone}\tdevice\n`),
      /exactly one online emulator\. Found: none/u,
    );
  assert.equal(selectOnlineDeviceId(mixedDevices), 'emulator-5554');
});

test('rejects more than one online emulator', () => {
  assert.throws(
    () => selectOnlineDeviceId(twoEmulators),
    /needs exactly one online emulator/u,
  );
});

test('gives Maestro the selected device', () => {
  assert.deepEqual(maestroArguments('emulator-5554', 'flow.yaml'), [
    '--device=emulator-5554',
    'test',
    '-e',
    'APP_ID=co.f12.gamecarry',
    'flow.yaml',
  ]);
});

test('rechecks the same sole device before Maestro starts', () => {
  assert.equal(
    requireSelectedDeviceStillSole(
      'emulator-5554',
      'List of devices attached\nemulator-5554\tdevice\n',
    ),
    'emulator-5554',
  );
  assert.throws(
    () =>
      requireSelectedDeviceStillSole(
        'emulator-5554',
        'List of devices attached\nemulator-5556\tdevice\n',
      ),
    /only online emulator is now emulator-5556/u,
  );
  assert.throws(
    () => requireSelectedDeviceStillSole('emulator-5554', twoEmulators),
    /needs exactly one online emulator/u,
  );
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
