function onlineDeviceIds(output) {
  return output
    .split(/\r?\n/u)
    .slice(1)
    .map((line) => line.trim().split(/\s+/u))
    .filter((fields) => fields.length >= 2 && fields[1] === 'device')
    .map((fields) => fields[0]);
}

/** Selects one online Android device without admitting stale ADB transports. */
export function selectOnlineDeviceId(output) {
  const devices = onlineDeviceIds(output);
  if (devices.length !== 1) {
    throw new Error(
      `Android smoke testing needs exactly one online device. Found: ${devices.join(', ') || 'none'}. Disconnect other devices and retry.`,
    );
  }
  return devices[0];
}

/** Proves that the one online device is still the device selected for this run. */
export function requireSelectedDeviceStillSole(selectedDeviceId, output) {
  const currentDeviceId = selectOnlineDeviceId(output);
  if (currentDeviceId !== selectedDeviceId) {
    throw new Error(
      `Android smoke testing selected ${selectedDeviceId}, but the only online device is now ${currentDeviceId}. Reconnect the original device and retry.`,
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
