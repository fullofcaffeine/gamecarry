import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const proof = await readFile(
  new URL('../src-gen/expohx/test/BuildMain.ts', import.meta.url),
  'utf8',
);
const host = await readFile(
  new URL(
    '../src-gen/expohx/document/OfficialExpoDocumentHost.ts',
    import.meta.url,
  ),
  'utf8',
);
const capability = await readFile(
  new URL(
    '../src-gen/expohx/document/ExpoDocumentCapabilities.ts',
    import.meta.url,
  ),
  'utf8',
);
const reader = await readFile(
  new URL('../src-gen/expohx/document/DocumentReader.ts', import.meta.url),
  'utf8',
);

const storageHost = await readFile(
  new URL(
    '../src-gen/expohx/document/OfficialAppStorageHost.ts',
    import.meta.url,
  ),
  'utf8',
);
const storage = await readFile(
  new URL('../src-gen/expohx/document/AppStorage.ts', import.meta.url),
  'utf8',
);

assert.match(proof, /import \{registerRootComponent\} from "expo"/);
assert.match(proof, /registerRootComponent\(Root\)/);
assert.doesNotMatch(proof, /\bany\b|\bDynamic\b|unsafeCast|gamecarry/i);

assert.match(host, /import \{getDocumentAsync\} from "expo-document-picker"/);
assert.match(
  host,
  /import \{File, Directory, FileMode, Paths\} from "expo-file-system"/,
);
assert.match(
  host,
  /import \{isAvailableAsync, shareAsync, getSharedPayloads, getResolvedSharedPayloadsAsync\} from "expo-sharing"/,
);
// The injected launcher only receives the provider URI of the admitted file.
assert.match(host, /launch\(new File\(local\)\.contentUri, mimeType\)/);
assert.doesNotMatch(host, /startActivityAsync|className|packageName|"extra"/);
// A shared link is refused before Expo resolves it with the network.
assert.match(
  capability,
  /shareType != "file" \|\| !.*startsWith\("content:\/\/"\)/,
);
assert.match(
  storageHost,
  /import \{Directory, File, Paths, FileMode\} from "expo-file-system"/,
);
assert.doesNotMatch(storageHost, /"overwrite": true/);
// Keep both sides of the file boundary in the generated-code audit.
assert.match(storage, /append\(bytes: Bytes\)/);
assert.match(storage, /class AppFileReader\b/);
assert.match(storage, /openRead\(document: /);
assert.match(storage, /openRead\(\): /);
assert.match(storage, /discard\(\): void/);
assert.match(storageHost, /remove\(path: /);
assert.match(storage, /read\(position: number, length: number\)/);
assert.match(capability, /"copyToCacheDirectory": true/);
assert.match(capability, /"multiple": false/);
assert.match(capability, /startsWith\("file:\/\/"\)/);
assert.doesNotMatch(
  `${host}\n${capability}\n${reader}\n${storageHost}\n${storage}`,
  /\bany\b|\bDynamic\b|unsafeCast|gamecarry/i,
);

process.stdout.write(
  'Expo root and document capabilities use direct strict native imports.\n',
);
