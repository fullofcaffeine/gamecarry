import { app, BrowserWindow } from 'electron';

import { createDesktopWindow } from './shell.mjs';

type RendererObservation = {
  readonly heading: string | null;
  readonly processType: string;
  readonly requireType: string;
  readonly bridgeKeys: readonly string[];
  readonly bridgeFrozen: boolean;
  readonly status: object | null;
  readonly verification: object;
  readonly wrongVersionVerification: object;
  readonly malformedVerification: object;
  readonly cancellation: object | null;
  readonly events: readonly object[];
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

function requireObjectArray(value: unknown, label: string): readonly object[] {
  if (!Array.isArray(value)) throw new Error(`${label} is not an array.`);
  return value.map((item, index) => requireRecord(item, `${label}[${index}]`));
}

function nullableRecord(value: unknown, label: string): object | null {
  return value === null ? null : requireRecord(value, label);
}

function decodeRendererObservation(value: unknown): RendererObservation {
  const record = requireRecord(value, 'Renderer observation');
  const rawHeading = ownValue(record, 'heading');
  if (rawHeading !== null && typeof rawHeading !== 'string')
    throw new Error('Renderer heading is not text or null.');
  const rawKeys = ownValue(record, 'bridgeKeys');
  if (!Array.isArray(rawKeys) || rawKeys.some((key) => typeof key !== 'string'))
    throw new Error('Renderer bridge keys are not a string array.');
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
    status: nullableRecord(ownValue(record, 'status'), 'Renderer status'),
    verification: requireRecord(
      ownValue(record, 'verification'),
      'Renderer verification response',
    ),
    wrongVersionVerification: requireRecord(
      ownValue(record, 'wrongVersionVerification'),
      'Renderer wrong-version response',
    ),
    malformedVerification: requireRecord(
      ownValue(record, 'malformedVerification'),
      'Renderer malformed response',
    ),
    cancellation: nullableRecord(
      ownValue(record, 'cancellation'),
      'Renderer cancellation response',
    ),
    events: requireObjectArray(
      ownValue(record, 'events'),
      'Renderer operation events',
    ),
    newWindowDenied: requireBoolean(
      ownValue(record, 'newWindowDenied'),
      'Renderer new-window flag',
    ),
  };
}

function smokeScenario(): 'valid' | 'cancel' {
  return process.env.GAMECARRY_ELECTRON_SMOKE_SCENARIO === 'cancel'
    ? 'cancel'
    : 'valid';
}

async function runSmoke(): Promise<void> {
  try {
    const window = await createDesktopWindow(false);
    const scenario = smokeScenario();
    const sourceId = process.env.GAMECARRY_DESKTOP_SOURCE_ID;
    if (sourceId === undefined)
      throw new Error('The smoke source ID is missing.');
    const rawRenderer: unknown = await window.webContents.executeJavaScript(
      `(async () => {
      const bridge = window.gamecarryDesktop;
      const status = await bridge.status();
      if (typeof status.sourceId !== 'string')
        throw new Error('The desktop host did not admit a smoke source.');
      const events = [];
      let cancellationPromise = null;
      const stopEvents = bridge.onOperationEvent((envelope) => {
        events.push(envelope);
        if (${JSON.stringify(scenario)} === 'cancel'
          && envelope.event.phase === 'hashing'
          && cancellationPromise === null) {
          cancellationPromise = bridge.cancelOperation({
            formatVersion: 'gamecarry.desktop.cancel-request@1',
            requestId: 'smoke-cancel-request',
            operationId: envelope.event.operationId
          });
        }
      });
      const verification = await bridge.verifyBundle({
        formatVersion: 'gamecarry.desktop.verify-request@1',
        requestId: 'smoke-${scenario}',
        sourceId: status.sourceId
      });
      const cancellation = cancellationPromise === null
        ? null
        : await cancellationPromise;
      const wrongVersionVerification = await bridge.verifyBundle({
        formatVersion: 'gamecarry.desktop.verify-request@2',
        requestId: 'smoke-wrong-version',
        sourceId: status.sourceId
      });
      const malformedVerification = await bridge.verifyBundle({
        formatVersion: 'gamecarry.desktop.verify-request@1',
        requestId: 'smoke-malformed',
        sourceId: status.sourceId,
        archiveBytes: 'must-not-cross-ipc'
      });
      stopEvents();
      return {
        heading: document.querySelector('#workspace-title')?.textContent ?? null,
        processType: typeof window.process,
        requireType: typeof window.require,
        bridgeKeys: typeof bridge === 'object' && bridge !== null
          ? Object.keys(bridge)
          : [],
        bridgeFrozen: typeof bridge === 'object' && bridge !== null
          ? Object.isFrozen(bridge)
          : false,
        status,
        verification,
        wrongVersionVerification,
        malformedVerification,
        cancellation,
        events,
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
        scenario,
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
