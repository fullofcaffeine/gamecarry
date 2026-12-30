import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { readdir, readFile, rm, stat } from 'node:fs/promises';
import { createRequire } from 'node:module';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import ts from 'typescript';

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
  path.join(appRoot, 'src-gen/gamecarry/mobile/flow/PhoneFlow.tsx'),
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
const readModule = (name) =>
  readFile(
    path.join(appRoot, 'src-gen/gamecarry/mobile', name + '.tsx'),
    'utf8',
  );
const screens = await readModule('ui/PhoneScreens');
const parts = await readModule('ui/Parts');
const words = await readModule('flow/PhoneTexts');
const backups = await readModule('core/AppBackups');
assert.match(parts, /import \{Pressable, Text, View\} from "react-native"/);
assert.match(generatedApp, /export function App\(\): JSX\.Element/);
assert.match(parts, /accessibilityRole="header"/);
assert.match(parts, /accessibilityRole="button"/);
assert.match(parts, /accessibilityRole="progressbar"/);
assert.match(screens, /testID="choose-backup"/);
assert.match(screens, /testID="choose-world-file"/);
assert.match(screens, /testID="open-in-minecraft"/);
assert.match(screens, /testID="save-copy"/);
assert.match(
  backups,
  /Platform\.OS == "android".*requireNativeModule\("GameCarryNative"\)/,
);
assert.match(
  backups,
  /openFile\(address, mimeType, "com\.mojang\.minecraftpe"\)/,
);
assert.match(generatedApp, /AppBackups\.program\(\)/);
assert.match(
  generatedDocumentHost,
  /import \{getDocumentAsync\} from "expo-document-picker"/,
);
assert.match(generatedDocumentCapability, /"copyToCacheDirectory": true/);
assert.match(generatedApp, /PhoneFlow\.reduce/);
assert.match(
  generatedApp,
  /import \{useState, useRef, useEffect\} from "react"/,
);
assert.match(
  generatedApp,
  /useEffect\(startOperation, \[model\.operations\]\)/,
);
assert.match(generatedWorkflow, /HandOver\.Opening/);
assert.match(generatedWorkflow, /HandOver\.HandedOver/);
assert.match(screens, /GameCarry cannot see what Minecraft did with the file/);
assert.match(haxeBuild, /^-lib react-native-hx$/m);
assert.doesNotMatch(haxeBuild, /packages\/react-native-hx/);
assert.match(
  reactNativeHxLibrary,
  /react-native-hx#a664dbe9e40660ba532984a725a8e4d73e6194bf/,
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
// Genes narrows Haxe enum payloads and closed event names in TS. Keep
// that list explicit so a new cast needs review, even in an exhaustive arm.
const screenCode = [
  generatedApp,
  generatedWorkflow,
  screens,
  parts,
  words,
].join('\n');
// Screen copy includes everyday phrases such as "at any time". Only the
// TypeScript keyword would erase a type.
for (const source of [generatedApp, generatedWorkflow, screens, parts, words]) {
  const tree = ts.createSourceFile(
    'screen.tsx',
    source,
    ts.ScriptTarget.Latest,
  );
  tree.forEachChild(function checkType(node) {
    assert.notEqual(
      node.kind,
      ts.SyntaxKind.AnyKeyword,
      'Untyped screen value at ' + node.pos,
    );
    node.forEachChild(checkType);
  });
}
const casts = [
  ...screenCode.matchAll(/Register\.unsafeCast<([^>]+>>?)\(/g),
].map((m) => m[1].slice(0, -1));
assert.deepEqual(
  new Set(casts),
  new Set([
    "'hardwareBackPress'",
    "'url'",
    'DocumentValidationFailure.SizeLimitExceeded',
    'HandOver.Opening',
    'Outcome.Success<boolean, PhoneProblem>',
    'Screen.Stuck<D, C>',
    'Screen.Working<D, C>',
    'Screen.WorldFileReady<D, C>',
    'Trouble.Work<D, C>',
    'Trouble.Arrival<D, C>',
    'never',
  ]),
);
assert.doesNotMatch(
  screenCode.replaceAll(/Register\.unsafeCast<[^>]+>>?\(/g, '('),
  /\bDynamic\b|unsafeCast|react-dom|window\.document|Reflect\.|Syntax\.code/,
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

  const manifest = await readFile(
    path.join(appRoot, 'android/app/src/main/AndroidManifest.xml'),
    'utf8',
  );
  const filters = [
    ...manifest.matchAll(/<intent-filter\b[^>]*>(.*?)<\/intent-filter>/gs),
  ].map((m) => m[1]);
  for (const action of ['VIEW', 'SEND']) {
    const archive = filters.find(
      (f) =>
        f.includes('android.intent.action.' + action + '"') &&
        f.includes('application/zip'),
    );
    assert.ok(archive, action);
    if (action === 'VIEW') assert.match(archive, /android:scheme="content"/);
    assert.doesNotMatch(
      archive,
      /android:scheme="file"|android:mimeType="\*\/\*"/,
    );
  }
  for (const permission of [
    'MANAGE_EXTERNAL_STORAGE',
    'READ_EXTERNAL_STORAGE',
    'WRITE_EXTERNAL_STORAGE',
  ]) {
    assert.match(
      manifest,
      new RegExp(
        'android.permission.' + permission + '"[^>]*tools:node="remove"',
      ),
    );
  }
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
