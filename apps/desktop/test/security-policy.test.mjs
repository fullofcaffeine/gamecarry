import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

import {
  APP_ENTRY_URL,
  CONTENT_SECURITY_POLICY,
  createMainWindowOptions,
  isAllowedTopLevelNavigation,
  isPathInside,
  resolveRendererAsset,
} from '../dist-electron/security-policy.mjs';

const packageRoot = fileURLToPath(new URL('../', import.meta.url));
const rendererRoot = path.resolve(packageRoot, '../web-react-proof/dist');

test('keeps the complete preload bridge in Haxe and Genes output', async () => {
  const [bridgeModule, preloadModule, bundledPreload] = await Promise.all([
    readFile(
      path.join(packageRoot, 'src-gen/gamecarry/desktop/DesktopBridge.ts'),
      'utf8',
    ),
    readFile(
      path.join(packageRoot, 'src-gen/gamecarry/desktop/BuildMain.ts'),
      'utf8',
    ),
    readFile(path.join(packageRoot, 'dist-electron/preload.cjs'), 'utf8'),
  ]);

  assert.match(
    bridgeModule,
    /schemaVersion: "gamecarry\.desktop-shell-status@1"/,
  );
  assert.match(bridgeModule, /exposesPrivilegedCommands: boolean/);
  assert.match(bridgeModule, /"exposesPrivilegedCommands": false/);
  assert.match(preloadModule, /import \{contextBridge\} from "electron"/);
  assert.match(
    preloadModule,
    /contextBridge\.exposeInMainWorld\("gamecarryDesktop", desktopPreloadBridge\(\)\)/,
  );

  for (const output of [bridgeModule, preloadModule])
    assert.doesNotMatch(
      output,
      /\b(?:Dynamic|Any|any|unknown|unsafeCast|ipcRenderer)\b/,
    );

  assert.match(bundledPreload, /exposeInMainWorld\("gamecarryDesktop"/);
  assert.doesNotMatch(bundledPreload, /ipcRenderer/);
});

test('creates one explicitly hardened renderer configuration', () => {
  const options = createMainWindowOptions('/private/preload.cjs');
  assert.deepEqual(options.webPreferences, {
    preload: '/private/preload.cjs',
    nodeIntegration: false,
    nodeIntegrationInWorker: false,
    nodeIntegrationInSubFrames: false,
    contextIsolation: true,
    sandbox: true,
    webSecurity: true,
    allowRunningInsecureContent: false,
    experimentalFeatures: false,
    webviewTag: false,
  });
});

test('allows only the exact application entry as top-level navigation', () => {
  assert.equal(isAllowedTopLevelNavigation(APP_ENTRY_URL), true);
  for (const rejected of [
    'https://example.com/',
    'http://127.0.0.1/',
    'file:///tmp/index.html',
    'gamecarry-app://other/index.html',
    'gamecarry-app://shell/other.html',
    'gamecarry-app://shell/index.html#unexpected',
    'gamecarry-app://shell/index.html?redirect=https://example.com',
  ])
    assert.equal(isAllowedTopLevelNavigation(rejected), false, rejected);
});

test('maps only contained renderer assets', () => {
  assert.equal(
    resolveRendererAsset(rendererRoot, APP_ENTRY_URL),
    path.join(rendererRoot, 'index.html'),
  );
  assert.equal(
    resolveRendererAsset(
      rendererRoot,
      'gamecarry-app://shell/assets/application.js',
    ),
    path.join(rendererRoot, 'assets/application.js'),
  );

  for (const rejected of [
    'gamecarry-app://shell/%2e%2e/package.json',
    'gamecarry-app://shell/%2Fetc/passwd',
    'gamecarry-app://shell/%5Cserver/share',
    'gamecarry-app://other/assets/application.js',
    'https://shell/assets/application.js',
  ])
    assert.equal(resolveRendererAsset(rendererRoot, rejected), null, rejected);

  assert.equal(
    isPathInside(rendererRoot, path.join(rendererRoot, 'index.html')),
    true,
  );
  assert.equal(isPathInside(rendererRoot, rendererRoot), false);
  assert.equal(
    isPathInside(rendererRoot, path.resolve(rendererRoot, '../package.json')),
    false,
  );
});

test('uses a restrictive content security policy', () => {
  for (const directive of [
    "default-src 'self'",
    "script-src 'self'",
    "frame-src 'none'",
    "worker-src 'none'",
    "object-src 'none'",
    "base-uri 'none'",
    "form-action 'none'",
    "frame-ancestors 'none'",
  ])
    assert.match(CONTENT_SECURITY_POLICY, new RegExp(directive));

  assert.doesNotMatch(
    CONTENT_SECURITY_POLICY,
    /unsafe-inline|unsafe-eval|https?:/,
  );
});
