import { realpath } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

import {
  app,
  BrowserWindow,
  nativeTheme,
  net,
  protocol,
  session,
  type WebContents,
} from 'electron';

import {
  APP_ENTRY_URL,
  APP_SCHEME,
  CONTENT_SECURITY_POLICY,
  createMainWindowOptions,
  isAllowedTopLevelNavigation,
  isPathInside,
  resolveRendererAsset,
} from './security-policy.mjs';

const moduleDirectory = path.dirname(fileURLToPath(import.meta.url));
const rendererRoot = path.resolve(moduleDirectory, '../dist-renderer');
const preloadPath = path.join(moduleDirectory, 'preload.cjs');

protocol.registerSchemesAsPrivileged([
  {
    scheme: APP_SCHEME,
    privileges: {
      standard: true,
      secure: true,
      supportFetchAPI: true,
      codeCache: true,
    },
  },
]);

app.enableSandbox();

function denyUnexpectedWebContents(contents: WebContents): void {
  contents.setWindowOpenHandler(() => ({ action: 'deny' }));
  contents.on('will-attach-webview', (event) => event.preventDefault());
  contents.on('will-navigate', (event, url) => {
    if (!isAllowedTopLevelNavigation(url)) event.preventDefault();
  });
  contents.on('will-redirect', (event, url) => {
    if (!isAllowedTopLevelNavigation(url)) event.preventDefault();
  });
}

app.on('web-contents-created', (_event, contents) => {
  denyUnexpectedWebContents(contents);
});

function installSessionPolicy(): void {
  session.defaultSession.setPermissionCheckHandler(() => false);
  session.defaultSession.setPermissionRequestHandler(
    (_contents, _permission, decision) => decision(false),
  );
  session.defaultSession.on('will-download', (event) => event.preventDefault());
}

async function registerRendererProtocol(): Promise<void> {
  const realRendererRoot = await realpath(rendererRoot);
  await protocol.handle(APP_SCHEME, async (request) => {
    const candidate = resolveRendererAsset(realRendererRoot, request.url);
    if (candidate === null) return new Response('Not found', { status: 404 });

    try {
      const realCandidate = await realpath(candidate);
      if (!isPathInside(realRendererRoot, realCandidate))
        return new Response('Not found', { status: 404 });

      const response = await net.fetch(
        pathToFileURL(realCandidate).toString(),
        {
          bypassCustomProtocolHandlers: true,
        },
      );
      if (!realCandidate.endsWith(`${path.sep}index.html`)) return response;

      const headers = new Headers(response.headers);
      headers.set('Content-Security-Policy', CONTENT_SECURITY_POLICY);
      return new Response(response.body, {
        status: response.status,
        statusText: response.statusText,
        headers,
      });
    } catch {
      return new Response('Not found', { status: 404 });
    }
  });
}

let prepared: Promise<void> | undefined;

/** Installs the one-process Electron policy once before any window loads. */
export function prepareDesktopShell(): Promise<void> {
  prepared ??= (async () => {
    await app.whenReady();
    installSessionPolicy();
    await registerRendererProtocol();
  })();
  return prepared;
}

/** Creates one sandboxed window after the shared policy is ready. */
export async function createDesktopWindow(
  showWhenReady = true,
): Promise<BrowserWindow> {
  await prepareDesktopShell();
  // The window has the color of the page before the page draws.
  const window = new BrowserWindow(
    createMainWindowOptions(preloadPath, nativeTheme.shouldUseDarkColors),
  );
  if (showWhenReady) window.once('ready-to-show', () => window.show());
  await window.loadURL(APP_ENTRY_URL);
  return window;
}
