import assert from 'node:assert/strict';
import { parseCanonicalJson } from '../../../../tools/cafetera-contract/source.mjs';

/** Validate the entire record before using an SDK path, image or Gradle argument. */
export function parseAndroidDevice(source) {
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
  return config;
}

/** Reports whether Android's package manager is ready to install the app. */
export function isPackageServiceReady(output) {
  return /^Service package: found\s*$/mu.test(output);
}

/** Reports whether Android completed boot and can install the application. */
export function isAndroidReady(bootCompleted, packageService) {
  return bootCompleted.trim() === '1' && isPackageServiceReady(packageService);
}

/** Narrows Android's reported primary ABI to a React Native build target. */
export function selectReactNativeArchitecture(output) {
  const architecture = output.trim();
  switch (architecture) {
    case 'arm64-v8a':
    case 'armeabi-v7a':
    case 'x86':
    case 'x86_64':
      return architecture;
    default:
      throw new Error(
        `Android smoke testing does not support the reported device ABI: ${architecture || 'empty'}`,
      );
  }
}

/** Run compilers in the background without throttling the live Android system. */
export function androidBuildCommand(args, platform, available) {
  const nice = '/usr/bin/nice';
  if (platform === 'win32' || !available(nice)) return args;
  const command = [nice, '-n', '10', ...args];
  const policy = '/usr/sbin/taskpolicy';
  return platform === 'darwin' && available(policy)
    ? [policy, '-b', ...command]
    : command;
}

/** Builds one bounded release target without retaining a Gradle daemon. */
export function androidReleaseBuildArguments(architecture) {
  return [
    '--no-daemon',
    '--max-workers=2',
    '-Dorg.gradle.jvmargs=-Xmx3072m -XX:MaxMetaspaceSize=1024m',
    '-Pkotlin.compiler.execution.strategy=in-process',
    `-PreactNativeArchitectures=${architecture}`,
    'app:assembleRelease',
  ];
}
