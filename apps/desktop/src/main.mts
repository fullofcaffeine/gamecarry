import { app, BrowserWindow, dialog } from 'electron';
import { basename, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

import { installDesktopIpcMain } from '../src-gen/main/desktop-ipc-main.js';
import { createDesktopWindow } from './shell.mjs';

const sourceRoot = process.env.GAMECARRY_DESKTOP_SOURCE_ROOT;
const sourceId = process.env.GAMECARRY_DESKTOP_SOURCE_ID;
const sourceObjectId = process.env.GAMECARRY_DESKTOP_SOURCE_OBJECT_ID;
const sourceValues = [sourceRoot, sourceId, sourceObjectId];
if (
  sourceValues.some((value) => value === undefined) &&
  sourceValues.some((value) => value !== undefined)
)
  throw new Error('The private desktop source binding is incomplete.');

const sources =
  sourceRoot === undefined ||
  sourceId === undefined ||
  sourceObjectId === undefined
    ? []
    : [
        {
          sourceId,
          providerId: 'desktop-local',
          sourceRoot,
          sourceObjectId,
        },
      ];

if (
  !installDesktopIpcMain(
    {
      workerModulePath: fileURLToPath(
        new URL('./utility-worker.cjs', import.meta.url),
      ),
      sources,
    },
    async (request) => {
      const selection = await dialog.showOpenDialog({
        title: request.title,
        properties: ['openFile'],
        filters: [
          {
            name: 'GameCarry backup bundle',
            extensions: request.extensions,
          },
        ],
      });
      if (selection.canceled || selection.filePaths.length !== 1) return null;
      const selectedPath = selection.filePaths[0];
      if (selectedPath === undefined) return null;
      return {
        sourceId: 'selected-backup',
        providerId: 'desktop-local',
        sourceRoot: dirname(selectedPath),
        sourceObjectId: basename(selectedPath),
      };
    },
  )
)
  throw new Error('The private desktop worker binding is invalid.');

function reportStartupFailure(problem: unknown): void {
  const message = problem instanceof Error ? problem.message : String(problem);
  process.stderr.write(`Desktop startup failed: ${message}\n`);
  app.exit(1);
}

if (process.env.GAMECARRY_ELECTRON_SMOKE === '1') {
  // Do not await Electron readiness during entry-module evaluation. Electron
  // emits `ready` only after this module has returned to its event loop.
  void import('./smoke.mjs').catch(reportStartupFailure);
} else {
  app.on('window-all-closed', () => {
    if (process.platform !== 'darwin') app.quit();
  });

  void createDesktopWindow().catch(reportStartupFailure);

  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) void createDesktopWindow();
  });
}
