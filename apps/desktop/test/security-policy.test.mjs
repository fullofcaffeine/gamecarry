import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

import {
  APP_ENTRY_URL,
  CONTENT_SECURITY_POLICY,
  createMainWindowOptions,
  WINDOW_BACKGROUND,
  isAllowedTopLevelNavigation,
  isPathInside,
  resolveRendererAsset,
} from '../dist-electron/security-policy.mjs';

const packageRoot = fileURLToPath(new URL('../', import.meta.url));
const rendererRoot = path.resolve(packageRoot, '../web-react-proof/dist');

test('keeps the complete desktop RPC bridge in Haxe and Genes output', async () => {
  const [
    bridgeModule,
    contractModule,
    ipcMainModule,
    ipcEntryModule,
    utilityProcessModule,
    supervisorModule,
    workerModule,
    preloadModule,
    bundledPreload,
  ] = await Promise.all([
    readFile(
      path.join(packageRoot, 'src-gen/gamecarry/desktop/DesktopBridge.ts'),
      'utf8',
    ),
    readFile(
      path.join(packageRoot, 'src-gen/gamecarry/desktop/DesktopIpcContract.ts'),
      'utf8',
    ),
    readFile(
      path.join(
        packageRoot,
        'src-gen/main/gamecarry/desktop/DesktopIpcMain.ts',
      ),
      'utf8',
    ),
    readFile(
      path.join(packageRoot, 'src-gen/main/gamecarry/desktop/BuildIpcMain.ts'),
      'utf8',
    ),
    readFile(
      path.join(
        packageRoot,
        'src-gen/main/gamecarry/desktop/ElectronDesktopUtilityProcess.ts',
      ),
      'utf8',
    ),
    readFile(
      path.join(
        packageRoot,
        'src-gen/main/gamecarry/desktop/DesktopWorkerSupervisor.ts',
      ),
      'utf8',
    ),
    readFile(
      path.join(
        packageRoot,
        'src-gen/worker/gamecarry/desktop/DesktopUtilityWorker.ts',
      ),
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
  assert.match(bridgeModule, /sourceId: string \| null/);
  assert.match(
    bridgeModule,
    /ipcRenderer\.invoke\("gamecarry\.desktop\.status@1", null\)/,
  );
  assert.match(
    bridgeModule,
    /"exposesPrivilegedCommands": false, "sourceId": null/,
  );
  assert.match(bridgeModule, /"authority": "bounded-worker-operations"/);
  assert.match(
    bridgeModule,
    /selectSource: \(arg0: DesktopSourceSelectRequest\) => globalThis\.Promise<DesktopSourceSelectResponse>/,
  );
  assert.match(
    bridgeModule,
    /verifyBundle: \(arg0: DesktopVerifyRequest\) => globalThis\.Promise<DesktopVerifyResponse>/,
  );
  assert.match(
    bridgeModule,
    /cancelOperation: \(arg0: DesktopCancelRequest\) => globalThis\.Promise<DesktopCancelResponse>/,
  );
  assert.match(
    bridgeModule,
    /onOperationEvent: \(arg0: \(\(arg0: DesktopSharedOperationEvent\) => void\)\) => \(\(\) => void\)/,
  );
  assert.match(preloadModule, /import \{contextBridge\} from "electron"/);
  assert.match(
    preloadModule,
    /contextBridge\.exposeInMainWorld\("gamecarryDesktop", desktopPreloadBridge\(\)\)/,
  );

  assert.match(
    ipcMainModule,
    /ipcMain\.handle\("gamecarry\.desktop\.source-select@1"/,
  );
  assert.match(
    ipcMainModule,
    /ipcMain\.handle\("gamecarry\.desktop\.verify@1"/,
  );
  assert.match(ipcMainModule, /DesktopIpcCodec\.verifyRequest\(raw\)/);
  assert.match(utilityProcessModule, /utilityProcess\.fork\(modulePath\)/);
  assert.match(supervisorModule, /DesktopWorkerCodec\.outbound\(raw\)/);
  assert.match(workerModule, /BundleVerificationOperation\.run/);
  assert.match(workerModule, /LocalFilesystemStore\.open/);
  assert.match(
    ipcEntryModule,
    /frame\.url == "gamecarry-app:\/\/shell\/index\.html"/,
  );
  assert.match(contractModule, /raw: unknown/);

  for (const output of [
    bridgeModule,
    contractModule,
    ipcMainModule,
    ipcEntryModule,
    utilityProcessModule,
    workerModule,
    preloadModule,
  ])
    assert.doesNotMatch(output, /\b(?:Dynamic|Any|any)\b/);

  // Haxe's standard Promise extern gives the unused rejection callback an
  // `any` reason. The supervisor never reads it; all expected failures become
  // typed DesktopWorkerRunResult values.
  assert.equal(
    supervisorModule.match(/_reject: \(\(reason: any\) => void\)/g)?.length,
    1,
  );
  assert.doesNotMatch(
    supervisorModule.replace(/_reject: \(\(reason: any\) => void\)/u, ''),
    /\b(?:Dynamic|Any|any)\b/,
  );

  const reviewedNullableProjection =
    contractModule.match(
      /Register\.unsafeCast<DesktopSharedOperationEvent>/g,
    ) ?? [];
  assert.equal(reviewedNullableProjection.length, 1);
  const reviewedNullableReceipt =
    supervisorModule.match(
      /Register\.unsafeCast<BundleVerificationReceipt \| null>/g,
    ) ?? [];
  assert.equal(reviewedNullableReceipt.length, 1);
  assert.doesNotMatch(
    supervisorModule.replace(
      /Register\.unsafeCast<BundleVerificationReceipt \| null>/u,
      '',
    ),
    /\bunsafeCast\b/,
  );
  for (const output of [
    bridgeModule,
    ipcMainModule,
    ipcEntryModule,
    utilityProcessModule,
    workerModule,
    preloadModule,
  ])
    assert.doesNotMatch(output, /\bunsafeCast\b/);

  assert.match(bundledPreload, /exposeInMainWorld\("gamecarryDesktop"/);
  assert.match(bundledPreload, /ipcRenderer\.invoke/);
  assert.doesNotMatch(
    bundledPreload,
    /exposeInMainWorld\("gamecarryDesktop",\s*(?:ipcRenderer|ipcMain)/,
  );
  assert.doesNotMatch(
    bridgeModule,
    /(?:send|invoke|channel|ipcRenderer|ipcMain):/,
  );
  assert.doesNotMatch(
    bridgeModule,
    /(?:sourceRoot|sourceObjectId|archiveBytes|utilityProcess|parentPort)/,
  );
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

test('gives the window the background color of the Shelf theme', async () => {
  // The build writes the theme from the Haxe value. Electron main keeps its
  // own copy of two colors, so this test fails if the two differ.
  const theme = await readFile(
    path.join(packageRoot, 'renderer/src-gen/shelf-theme.css'),
    'utf8',
  );
  const backgrounds = [
    ...theme.matchAll(/--ui-background: (#[0-9a-f]{6});/gu),
  ].map((match) => match[1]);
  assert.equal(backgrounds[0], WINDOW_BACKGROUND.light);
  assert.deepEqual(
    [...new Set(backgrounds.slice(1))],
    [WINDOW_BACKGROUND.dark],
    'Every dark rule of the theme has the dark window background.',
  );
  assert.equal(
    createMainWindowOptions('/private/preload.cjs').backgroundColor,
    WINDOW_BACKGROUND.light,
  );
  assert.equal(
    createMainWindowOptions('/private/preload.cjs', true).backgroundColor,
    WINDOW_BACKGROUND.dark,
  );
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
