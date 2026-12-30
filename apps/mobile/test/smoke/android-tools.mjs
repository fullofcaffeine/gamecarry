import { access, constants, readFile } from 'node:fs/promises';
import { homedir } from 'node:os';
import path from 'node:path';

import { run } from './process.mjs';

/** A person must install something before the test can start. */
export class MissingToolsError extends Error {
  exitCode = 2;
}

const defaultSdk = {
  darwin: ['Library', 'Android', 'sdk'],
  linux: ['Android', 'Sdk'],
};
const processorOf = { 'arm64-v8a': 'arm64', x86_64: 'x64' };

/** The Android tools are not on PATH after a normal installation. */
export function sdkRoot(env) {
  return (
    env.ANDROID_HOME ||
    path.join(homedir(), ...(defaultSdk[process.platform] ?? []))
  );
}

/** The name that `sdkmanager` gives to the image. */
export function imagePackage(device) {
  return `system-images;android-${device.apiLevel};${device.imageTag};${device.abi}`;
}

/** Compares "12" with "12.0", because the tools do not agree about the zero. */
function sameVersion(left, right) {
  return left.replace(/(\.0)+$/u, '') === right.replace(/(\.0)+$/u, '');
}

async function revision(directory) {
  try {
    const properties = await readFile(
      path.join(directory, 'source.properties'),
      'utf8',
    );
    return /^Pkg\.Revision\s*=\s*(\S+)/mu.exec(properties)?.[1] ?? null;
  } catch {
    return null;
  }
}

async function versionFrom(command, args, pattern, env, signal) {
  try {
    const { stdout, stderr } = await run(command, args, {
      capture: true,
      timeout: 180_000,
      signal,
      env,
    });
    const version = pattern.exec(stdout + '\n' + stderr)?.[1];
    if (!version)
      throw new Error('Unrecognized version output from ' + command);
    return version;
  } catch (error) {
    if (error.code === 'ENOENT') return null;
    throw new MissingToolsError(
      'Cannot verify ' + command + '. ' + error.message,
    );
  }
}

/**
 * Finds the tools of the test and reads their versions. It installs nothing.
 * The image must have the exact revision, because it decides how the phone
 * behaves. Another version of a tool is only reported.
 */
export async function findTools({ device, tools }, env, signal) {
  if (!(process.platform in defaultSdk))
    throw new MissingToolsError(
      'The Android test runs on macOS and Linux only.',
    );
  if (processorOf[device.abi] !== process.arch)
    throw new MissingToolsError(
      `The Android test has an image for ${device.abi} only. This computer has a processor of the type ${process.arch}.`,
    );

  const sdk = sdkRoot(env);
  const directories = {
    'android-command-line-tools': path.join(sdk, 'cmdline-tools', 'latest'),
    'android-platform-tools': path.join(sdk, 'platform-tools'),
    'android-emulator': path.join(sdk, 'emulator'),
  };
  const image = imagePackage(device);
  const java = env.JAVA_HOME ? path.join(env.JAVA_HOME, 'bin', 'java') : 'java';
  const [javaVersion, maestroVersion, imageRevision, ...sdkVersions] =
    await Promise.all([
      versionFrom(java, ['-version'], /version "([^"]+)"/u, env, signal),
      versionFrom('maestro', ['--version'], /(\d+\.\d+\.\d+)/u, env, signal),
      revision(path.join(sdk, ...image.split(';'))),
      ...Object.values(directories).map(revision),
    ]);
  signal.throwIfAborted();
  const found = {
    'java-temurin': javaVersion,
    maestro: maestroVersion,
    ...Object.fromEntries(
      Object.keys(directories).map((name, index) => [name, sdkVersions[index]]),
    ),
  };

  const programs = {
    adb: path.join(directories['android-platform-tools'], 'adb'),
    emulator: path.join(directories['android-emulator'], 'emulator'),
    avdmanager: path.join(
      directories['android-command-line-tools'],
      'bin',
      'avdmanager',
    ),
  };
  const steps = [];
  for (const executable of Object.values(programs)) {
    try {
      await access(executable, constants.X_OK);
    } catch {
      steps.push('Missing or non-executable SDK program ' + executable);
    }
  }
  if (javaVersion === null || !(Number.parseInt(javaVersion, 10) >= 17))
    steps.push('Install Java 17 from https://adoptium.net/ and retry.');
  if (found['android-command-line-tools'] === null)
    steps.push(
      `Install "Android SDK Command-line Tools (latest)" with the SDK Manager of Android Studio into ${sdk}, or set ANDROID_HOME to your Android SDK.`,
    );
  const packages = [
    ...(found['android-platform-tools'] === null ? ['platform-tools'] : []),
    ...(found['android-emulator'] === null ? ['emulator'] : []),
    ...(imageRevision === null ? [image] : []),
  ];
  if (packages.length > 0)
    steps.push(
      `Run: "${path.join(directories['android-command-line-tools'], 'bin', 'sdkmanager')}" ${packages.map((name) => `"${name}"`).join(' ')}`,
    );
  else if (!sameVersion(imageRevision, String(device.imageRevision)))
    steps.push(
      `The image ${image} has the revision ${imageRevision}, and the test needs ${device.imageRevision}. Install that revision, or change the revision in android-device.json and in caf/.`,
    );
  if (maestroVersion === null)
    steps.push(
      'Install Maestro from https://get.maestro.mobile.dev and put maestro on PATH.',
    );
  if (steps.length > 0)
    throw new MissingToolsError(
      ['The Android test cannot start. It downloads no tool itself.']
        .concat(steps.map((step) => `- ${step}`))
        .join('\n'),
    );

  const others = Object.entries(tools).filter(
    ([name, version]) => !sameVersion(found[name], version),
  );
  return {
    sdk,
    ...programs,
    summary:
      others.length === 0
        ? `all ${Object.keys(tools).length} tools have the reviewed version`
        : others
            .map(
              ([name, version]) =>
                `${name} is ${found[name]}, and the reviewed version is ${version}`,
            )
            .join('; '),
  };
}
