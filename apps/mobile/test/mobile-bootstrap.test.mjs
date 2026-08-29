import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { readdir, readFile, rm, stat } from 'node:fs/promises';
import { createRequire } from 'node:module';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const appRoot = fileURLToPath(new URL('../', import.meta.url));
const root = fileURLToPath(new URL('../../../', import.meta.url));
const pnpm = process.env.npm_execpath;

assert(pnpm, 'npm_execpath must identify the reviewed pnpm executable.');

function run(args) {
  execFileSync(process.execPath, [pnpm, ...args], {
    cwd: appRoot,
    env: { ...process.env, CI: '1' },
    stdio: 'inherit',
  });
}

async function filesUnder(directory) {
  const entries = await readdir(directory, { withFileTypes: true });
  const files = [];

  for (const entry of entries) {
    const absolute = path.join(directory, entry.name);
    if (entry.isDirectory()) files.push(...(await filesUnder(absolute)));
    else if (entry.isFile()) files.push(absolute);
  }

  return files;
}

async function nativeDigest() {
  const records = [];

  for (const platform of ['android', 'ios']) {
    const directory = path.join(appRoot, platform);
    for (const absolute of await filesUnder(directory)) {
      const rawContents = await readFile(absolute);
      const metadata = await stat(absolute);
      const relative = path
        .relative(appRoot, absolute)
        .replaceAll(path.sep, '/');
      let contents = rawContents;

      if (relative === 'ios/GameCarry.xcodeproj/project.pbxproj') {
        const source = rawContents.toString('utf8');
        const buildPhase =
          /[A-F0-9]{24}(?= \/\* \[Expo Dev Launcher\] Strip Local Network Keys for Release \*\/)/g;
        const occurrences = source.match(buildPhase) ?? [];
        assert.equal(
          occurrences.length,
          2,
          'Expo Dev Client build-phase identity changed unexpectedly.',
        );
        contents = Buffer.from(
          source.replaceAll(buildPhase, 'EXPODEVCLIENTBUILDID0000'),
        );
      }

      records.push({
        path: relative,
        bytes: metadata.size,
        sha256: createHash('sha256').update(contents).digest('hex'),
      });
    }
  }

  records.sort((left, right) => left.path.localeCompare(right.path, 'en'));
  return createHash('sha256').update(JSON.stringify(records)).digest('hex');
}

run(['exec', 'haxe', 'build.hxml']);
run(['exec', 'tsc', '--noEmit']);
run(['exec', 'expo', 'config', '--type', 'public']);

const generatedEntry = await readFile(
  path.join(appRoot, 'src-gen/index.tsx'),
  'utf8',
);
const generatedMain = await readFile(
  path.join(appRoot, 'src-gen/gamecarry/mobile/Main.tsx'),
  'utf8',
);
const generatedApp = await readFile(
  path.join(appRoot, 'src-gen/gamecarry/mobile/App.tsx'),
  'utf8',
);
const generatedWorkflow = await readFile(
  path.join(
    appRoot,
    'src-gen/gamecarry/mobile/handoff/MobileHandoffWorkflow.tsx',
  ),
  'utf8',
);
const generatedDocumentHost = await readFile(
  path.join(appRoot, 'src-gen/expohx/document/OfficialExpoDocumentHost.tsx'),
  'utf8',
);
const generatedDocumentCapability = await readFile(
  path.join(appRoot, 'src-gen/expohx/document/ExpoDocumentCapabilities.tsx'),
  'utf8',
);
const haxeBuild = await readFile(path.join(appRoot, 'build.hxml'), 'utf8');
const reactNativeHxLibrary = await readFile(
  path.join(root, 'haxe_libraries/react-native-hx.hxml'),
  'utf8',
);
const mobilePackage = JSON.parse(
  await readFile(path.join(appRoot, 'package.json'), 'utf8'),
);
const babelConfiguration = await readFile(
  path.join(appRoot, 'babel.config.cjs'),
  'utf8',
);
const appRequire = createRequire(import.meta.url);
const expoPackage = appRequire.resolve('expo/package.json');
const expoRequire = createRequire(expoPackage);
const metroPackage = expoRequire.resolve('metro/package.json');
const metroRequire = createRequire(metroPackage);
const metroImageSizeEntry = metroRequire.resolve('image-size');
const metroImageSize = metroRequire('image-size');
const metroImageSizePackage = JSON.parse(
  await readFile(
    path.join(path.dirname(metroImageSizeEntry), '..', 'package.json'),
    'utf8',
  ),
);
const reactNativePackage = appRequire.resolve('react-native/package.json');
const reactNativeLoader = path.join(
  path.dirname(reactNativePackage),
  'Libraries/LogBox/UI/LogBoxImages/loader.png',
);
const loaderDimensions = metroImageSize(reactNativeLoader);

assert.match(generatedEntry, /Main\.main\(\)/);
assert.match(generatedMain, /import \{registerRootComponent\} from "expo"/);
assert.match(generatedMain, /registerRootComponent\(App\)/);
assert.match(
  generatedApp,
  /import \{StyleSheet, View, Text, Pressable\} from "react-native"/,
);
assert.match(generatedApp, /export function App\(\): JSX\.Element/);
assert.match(generatedApp, /accessibilityRole="header"/);
assert.match(generatedApp, /accessibilityRole="button"/);
assert.match(generatedApp, /testID="choose-backup"/);
assert.match(
  generatedDocumentHost,
  /import \{getDocumentAsync\} from "expo-document-picker"/,
);
assert.match(generatedDocumentCapability, /"copyToCacheDirectory": true/);
assert.match(generatedApp, /MobileHandoffWorkflow\.reduce/);
assert.match(generatedApp, /import \{useState, useRef\} from "react"/);
assert.match(generatedApp, /operationSequence\.current = operationId/);
assert.match(generatedWorkflow, /Verification has not run yet/);
assert.match(generatedWorkflow, /HandoffAcceptedImportUnconfirmed/);
assert.match(generatedWorkflow, /Import is not confirmed/);
assert.match(haxeBuild, /^-lib react-native-hx$/m);
assert.doesNotMatch(haxeBuild, /packages\/react-native-hx/);
assert.match(
  reactNativeHxLibrary,
  /react-native-hx#2ee41f1a1a3513cabf713019ef7ab0bde427d88f/,
);
assert.equal(
  mobilePackage.devDependencies['@gamecarry/react-native-hx'],
  undefined,
);
assert.match(babelConfiguration, /allowDeclareFields: true/);
assert.doesNotMatch(
  babelConfiguration,
  /overrides\s*:/,
  'Metro cache-key loading requires a file-name-independent Babel config.',
);
assert.doesNotMatch(
  generatedApp,
  /\bany\b|\bDynamic\b|unsafeCast|react-dom|document\./,
);
const workflowNarrowingCasts = [
  ...generatedWorkflow.matchAll(/Register\.unsafeCast<([^>]+)>/g),
].map((match) => match[1]);
assert.deepEqual(workflowNarrowingCasts, [
  'MobileHandoffState.Selecting',
  'MobileHandoffState.Verifying',
  'MobileHandoffState.HandingOff',
]);
assert.doesNotMatch(
  generatedWorkflow.replaceAll(/Register\.unsafeCast<[^>]+>/g, ''),
  /\bany\b|\bDynamic\b|unsafeCast|Reflect\.|Syntax\.code/,
);
assert.equal(metroImageSizePackage.version, '1.2.2-gamecarry.1');
assert.deepEqual(loaderDimensions, {
  height: 44,
  type: 'png',
  width: 44,
});

await rm(path.join(appRoot, 'android'), { force: true, recursive: true });
await rm(path.join(appRoot, 'ios'), { force: true, recursive: true });

try {
  run(['exec', 'expo', 'prebuild', '--clean', '--no-install']);
  const first = await nativeDigest();

  run(['exec', 'expo', 'prebuild', '--clean', '--no-install']);
  const second = await nativeDigest();

  assert.equal(
    second,
    first,
    'Clean Expo prebuild output is not deterministic.',
  );

  const gradleProperties = await readFile(
    path.join(appRoot, 'android', 'gradle.properties'),
    'utf8',
  );
  const podfileProperties = await readFile(
    path.join(appRoot, 'ios', 'Podfile.properties.json'),
    'utf8',
  );

  assert.match(gradleProperties, /newArchEnabled=true/);
  assert.match(podfileProperties, /"ios\.deploymentTarget": "16\.4"/);
  process.stdout.write(
    `Verified deterministic Expo native projects (${first}).\n`,
  );
} finally {
  await rm(path.join(appRoot, 'android'), { force: true, recursive: true });
  await rm(path.join(appRoot, 'ios'), { force: true, recursive: true });
}

const rootPackage = JSON.parse(
  await readFile(path.join(root, 'package.json'), 'utf8'),
);
assert.equal(
  rootPackage.scripts['dev:mobile'],
  'pnpm --filter @gamecarry/mobile start',
);
