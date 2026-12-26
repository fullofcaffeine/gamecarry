import path from 'node:path';

import type { BrowserWindowConstructorOptions } from 'electron';

export const APP_SCHEME = 'gamecarry-app';
export const APP_HOST = 'shell';
export const APP_ORIGIN = `${APP_SCHEME}://${APP_HOST}`;
export const APP_ENTRY_URL = `${APP_ORIGIN}/index.html`;

export const CONTENT_SECURITY_POLICY = [
  "default-src 'self'",
  "script-src 'self'",
  "style-src 'self'",
  "img-src 'self' data:",
  "font-src 'self'",
  "connect-src 'self'",
  "frame-src 'none'",
  "worker-src 'none'",
  "media-src 'none'",
  "manifest-src 'none'",
  "object-src 'none'",
  "base-uri 'none'",
  "form-action 'none'",
  "frame-ancestors 'none'",
].join('; ');

/**
 * The color of the window before the page draws.
 *
 * These are the two window backgrounds of the Shelf theme
 * (`gamecarry.design.ShelfTheme`). Electron main cannot read the Haxe theme,
 * so `test/security-policy.test.mjs` compares these values with the generated
 * theme style sheet.
 */
export const WINDOW_BACKGROUND = Object.freeze({
  light: '#e9ecf8',
  dark: '#10142b',
});

export function createMainWindowOptions(
  preloadPath: string,
  dark = false,
): BrowserWindowConstructorOptions {
  return {
    width: 1280,
    height: 820,
    minWidth: 960,
    minHeight: 640,
    show: false,
    backgroundColor: dark ? WINDOW_BACKGROUND.dark : WINDOW_BACKGROUND.light,
    webPreferences: {
      preload: preloadPath,
      nodeIntegration: false,
      nodeIntegrationInWorker: false,
      nodeIntegrationInSubFrames: false,
      contextIsolation: true,
      sandbox: true,
      webSecurity: true,
      allowRunningInsecureContent: false,
      experimentalFeatures: false,
      webviewTag: false,
    },
  };
}

export function isAllowedTopLevelNavigation(rawUrl: string): boolean {
  try {
    const url = new URL(rawUrl);
    return (
      url.protocol === `${APP_SCHEME}:` &&
      url.hostname === APP_HOST &&
      url.username === '' &&
      url.password === '' &&
      url.port === '' &&
      url.pathname === '/index.html' &&
      url.search === '' &&
      url.hash === ''
    );
  } catch {
    return false;
  }
}

/**
 * Maps one private-scheme request to the built renderer without accepting URL
 * traversal or a second authority root. The caller still verifies real paths
 * before it reads the selected file.
 */
export function resolveRendererAsset(
  rendererRoot: string,
  rawUrl: string,
): string | null {
  if (/%(?:2e|2f|5c)/i.test(rawUrl)) return null;

  let url: URL;
  try {
    url = new URL(rawUrl);
  } catch {
    return null;
  }

  if (
    url.protocol !== `${APP_SCHEME}:` ||
    url.hostname !== APP_HOST ||
    url.username !== '' ||
    url.password !== '' ||
    url.port !== '' ||
    url.search !== ''
  )
    return null;

  let pathname: string;
  try {
    pathname = decodeURIComponent(url.pathname);
  } catch {
    return null;
  }

  if (pathname === '/') pathname = '/index.html';
  if (pathname.includes('\\') || pathname.includes('\0')) return null;

  const segments = pathname.split('/');
  if (segments.some((segment) => segment === '.' || segment === '..'))
    return null;

  const root = path.resolve(rendererRoot);
  const candidate = path.resolve(root, `.${pathname}`);
  const relative = path.relative(root, candidate);
  if (relative === '' || relative.startsWith('..') || path.isAbsolute(relative))
    return null;

  return candidate;
}

export function isPathInside(rootPath: string, candidatePath: string): boolean {
  const relative = path.relative(rootPath, candidatePath);
  return (
    relative !== '' && !relative.startsWith('..') && !path.isAbsolute(relative)
  );
}
