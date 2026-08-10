import { readFile } from 'node:fs/promises';

const productionFiles = [
  'src-gen/gamecarry/storage/dropbox/DropboxStorageProvider.ts',
  'src-gen/gamecarry/storage/dropbox/DropboxTransport.ts',
  'src-gen/gamecarry/storage/dropbox/DropboxTypes.ts',
];

const source = (
  await Promise.all(
    productionFiles.map((file) =>
      readFile(new URL(`../${file}`, import.meta.url), 'utf8'),
    ),
  )
).join('\n');

for (const forbidden of [
  /\bany\b/,
  /\bReflect\b/,
  /unsafeCast/,
  /createElement/,
]) {
  if (forbidden.test(source)) {
    throw new Error(
      `Generated Dropbox production modules contain forbidden output: ${forbidden}`,
    );
  }
}

if (!source.includes('export class DropboxStorageProvider')) {
  throw new Error(
    'Generated output must expose the typed Dropbox storage adapter.',
  );
}

if (!source.includes('interface DropboxTransport')) {
  throw new Error(
    'Generated output must retain the closed Dropbox transport interface.',
  );
}

console.log('Verified strict generated Dropbox production modules.');
