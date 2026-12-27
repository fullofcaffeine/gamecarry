/**
 * ADB gives this form of name only to an emulator on this computer. A phone has
 * the serial number of its maker, or a network address.
 */
const EMULATOR_ID = /^emulator-\d+$/u;

function onlineEmulatorIds(output) {
  return output
    .split(/\r?\n/u)
    .slice(1)
    .map((line) => line.trim().split(/\s+/u))
    .filter((fields) => fields.length >= 2 && fields[1] === 'device')
    .map((fields) => fields[0])
    .filter((deviceId) => EMULATOR_ID.test(deviceId));
}

/**
 * Selects the one online emulator. The test installs an app and uses the
 * screen, so a connected phone of a person is never selected, also when it is
 * the only device.
 */
export function selectOnlineDeviceId(output) {
  const devices = onlineEmulatorIds(output);
  if (devices.length !== 1) {
    throw new Error(
      `Android smoke testing needs exactly one online emulator. Found: ${devices.join(', ') || 'none'}. It does not use a connected phone. Start one emulator, stop the others, and retry.`,
    );
  }
  return devices[0];
}

/** Proves that the one online emulator is still the one selected for this run. */
export function requireSelectedDeviceStillSole(selectedDeviceId, output) {
  const currentDeviceId = selectOnlineDeviceId(output);
  if (currentDeviceId !== selectedDeviceId) {
    throw new Error(
      `Android smoke testing selected ${selectedDeviceId}, but the only online emulator is now ${currentDeviceId}. Start the original emulator and retry.`,
    );
  }
  return currentDeviceId;
}

/** Reports whether Android's package manager is ready to install the app. */
export function isPackageServiceReady(output) {
  return /^Service package: found\s*$/mu.test(output);
}

/** Reports whether Android completed boot and can install the application. */
export function isAndroidReady(bootCompleted, packageService) {
  return bootCompleted.trim() === '1' && isPackageServiceReady(packageService);
}

/** Maestro selects a device itself unless it gets one, so the test names it. */
export function maestroArguments(deviceId, flow) {
  return [
    `--device=${deviceId}`,
    'test',
    '-e',
    'APP_ID=co.f12.gamecarry',
    flow,
  ];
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
