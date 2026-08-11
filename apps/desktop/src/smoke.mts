import { app, BrowserWindow } from 'electron';

import { createDesktopWindow } from './shell.mjs';

type RendererObservation = {
  readonly heading: string | null;
  readonly processType: string;
  readonly requireType: string;
  readonly bridgeKeys: readonly string[];
  readonly bridgeFrozen: boolean;
  readonly status: {
    readonly schemaVersion: string;
    readonly runtime: string;
    readonly authority: string;
    readonly exposesPrivilegedCommands: boolean;
  } | null;
  readonly newWindowDenied: boolean;
};

const marker = 'GAMECARRY_ELECTRON_SMOKE ';

function ownValue(value: object, field: string): unknown {
  return Object.getOwnPropertyDescriptor(value, field)?.value;
}

function requireRecord(value: unknown, label: string): object {
  if (typeof value !== 'object' || value === null || Array.isArray(value))
    throw new Error(`${label} is not a record.`);
  return value;
}

function requireString(value: unknown, label: string): string {
  if (typeof value !== 'string') throw new Error(`${label} is not a string.`);
  return value;
}

function requireBoolean(value: unknown, label: string): boolean {
  if (typeof value !== 'boolean') throw new Error(`${label} is not a boolean.`);
  return value;
}

function decodeRendererObservation(value: unknown): RendererObservation {
  const record = requireRecord(value, 'Renderer observation');
  const rawHeading = ownValue(record, 'heading');
  if (rawHeading !== null && typeof rawHeading !== 'string')
    throw new Error('Renderer heading is not text or null.');

  const rawKeys = ownValue(record, 'bridgeKeys');
  if (!Array.isArray(rawKeys) || rawKeys.some((key) => typeof key !== 'string'))
    throw new Error('Renderer bridge keys are not a string array.');

  const rawStatus = ownValue(record, 'status');
  let status: RendererObservation['status'] = null;
  if (rawStatus !== null) {
    const statusRecord = requireRecord(rawStatus, 'Renderer status');
    status = {
      schemaVersion: requireString(
        ownValue(statusRecord, 'schemaVersion'),
        'Renderer status schema',
      ),
      runtime: requireString(
        ownValue(statusRecord, 'runtime'),
        'Renderer status runtime',
      ),
      authority: requireString(
        ownValue(statusRecord, 'authority'),
        'Renderer status authority',
      ),
      exposesPrivilegedCommands: requireBoolean(
        ownValue(statusRecord, 'exposesPrivilegedCommands'),
        'Renderer privileged-command flag',
      ),
    };
  }

  return {
    heading: rawHeading,
    processType: requireString(
      ownValue(record, 'processType'),
      'Renderer process type',
    ),
    requireType: requireString(
      ownValue(record, 'requireType'),
      'Renderer require type',
    ),
    bridgeKeys: rawKeys,
    bridgeFrozen: requireBoolean(
      ownValue(record, 'bridgeFrozen'),
      'Renderer bridge frozen flag',
    ),
    status,
    newWindowDenied: requireBoolean(
      ownValue(record, 'newWindowDenied'),
      'Renderer new-window flag',
    ),
  };
}

async function runSmoke(): Promise<void> {
  try {
    const window = await createDesktopWindow(false);
    // Electron declares this host boundary as `any`. Contain it in `unknown`
    // and validate every field before the smoke test trusts the observation.
    const rawRenderer: unknown = await window.webContents.executeJavaScript(
      `(() => {
      const bridge = window.gamecarryDesktop;
      return {
        heading: document.querySelector('h1')?.textContent ?? null,
        processType: typeof window.process,
        requireType: typeof window.require,
        bridgeKeys: typeof bridge === 'object' && bridge !== null
          ? Object.keys(bridge)
          : [],
        bridgeFrozen: typeof bridge === 'object' && bridge !== null
          ? Object.isFrozen(bridge)
          : false,
        status: typeof bridge === 'object' && bridge !== null
          ? bridge.status
          : null,
        newWindowDenied: window.open('https://example.com') === null
      };
    })()`,
    );
    const renderer = decodeRendererObservation(rawRenderer);

    await window.webContents.executeJavaScript(
      `window.location.href = 'https://example.com/'`,
    );
    await new Promise((resolve) => setTimeout(resolve, 100));

    process.stdout.write(
      `${marker}${JSON.stringify({
        renderer,
        currentUrl: window.webContents.getURL(),
        windowCount: BrowserWindow.getAllWindows().length,
      })}\n`,
    );
    window.destroy();
    app.quit();
  } catch (problem) {
    const message =
      problem instanceof Error ? problem.message : String(problem);
    process.stderr.write(`Electron smoke failed: ${message}\n`);
    app.exit(1);
  }
}

void runSmoke();
