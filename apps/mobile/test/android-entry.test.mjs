import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';

const { expo } = JSON.parse(
  readFileSync(new URL('../app.json', import.meta.url)),
);
const archives = [
  'application/octet-stream',
  'application/zip',
  'application/x-zip-compressed',
];

test('Open with only advertises content documents for supported archive types', () => {
  const view = expo.android.intentFilters.filter((f) => f.action === 'VIEW');
  assert.equal(view.length, 1);
  assert.deepEqual(view[0].category, ['DEFAULT']);
  assert.deepEqual(
    view[0].data,
    archives.map((mimeType) => ({ scheme: 'content', mimeType })),
  );
});

test('Android accepts a single shared archive without wide storage access', () => {
  const share = expo.plugins.find((p) => p[0] === 'expo-sharing');
  assert.deepEqual(share?.[1].android, {
    enabled: true,
    singleShareMimeTypes: archives,
  });
  assert.ok(
    expo.android.blockedPermissions.includes(
      'android.permission.MANAGE_EXTERNAL_STORAGE',
    ),
  );
});

const module = readFileSync(
  new URL(
    '../modules/gamecarry-native/android/src/main/java/co/f12/gamecarry/nativework/GameCarryNativeModule.kt',
    import.meta.url,
  ),
  'utf8',
);
test('Expo can register every shared class before the first screen', () => {
  // The pinned ClassComponentBuilder rejects a missing constructor even
  // when JavaScript obtains all instances through a module function.
  for (const type of ['SharedDigest', 'SharedEntryReader']) {
    const body = module
      .split('Class(' + type + '::class) {')[1]
      ?.split('\n    }')[0];
    assert.match(body, /\bConstructor\s*[(\{]/, type);
  }
});

test('Android offers the file to the chosen package with read access only', () => {
  assert.match(module, /\.setPackage\(targetPackage\)/);
  assert.match(module, /\.addFlags\(Intent\.FLAG_GRANT_READ_URI_PERMISSION\)/);
  assert.doesNotMatch(
    module,
    /FLAG_GRANT_WRITE_URI_PERMISSION|FLAG_GRANT_PERSISTABLE_URI_PERMISSION/,
  );
  assert.match(module, /uri\.authority == .*\.FileSystemFileProvider/);
});
