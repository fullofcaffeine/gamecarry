import { app, BrowserWindow } from 'electron';

import '../src-gen/main/desktop-ipc-main.js';
import { createDesktopWindow } from './shell.mjs';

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
