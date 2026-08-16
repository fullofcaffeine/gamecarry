import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const entry = await readFile(
  new URL('../src-gen/electronhx/test/BuildMain.ts', import.meta.url),
  'utf8',
);

assert.match(
  entry,
  /import \{contextBridge, ipcMain, ipcRenderer\} from "electron"/,
);
assert.match(
  entry,
  /contextBridge\.exposeInMainWorld\("electronHxProof", \{"schemaVersion": "electron-hx\.context-bridge-proof@1", "ready": true\}\)/,
);
assert.match(
  entry,
  /ipcMain\.handle\("electron-hx\.proof", function \(_event: import\('electron'\)\.IpcMainInvokeEvent, request: unknown\)/,
);
assert.match(
  entry,
  /ipcRenderer\.invoke\("electron-hx\.proof", \{"schemaVersion": "electron-hx\.ipc-proof@1"\}\)/,
);
assert.doesNotMatch(entry, /\bany\b|unsafeCast|gamecarry/i);

process.stdout.write('Electron Haxe bridge and IPC output is exact.\n');
