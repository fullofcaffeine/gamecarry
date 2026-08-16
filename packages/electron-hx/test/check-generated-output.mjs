import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const entry = await readFile(
  new URL('../src-gen/electronhx/test/BuildMain.ts', import.meta.url),
  'utf8',
);

assert.match(
  entry,
  /import \{contextBridge, ipcMain, ipcRenderer, utilityProcess\} from "electron"/,
);
assert.match(entry, /import \* as UtilityProcessRuntime from "node:process"/);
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
assert.match(entry, /utilityProcess\.fork\("\/private\/worker\.mjs"\)/);
assert.match(entry, /worker\.on\("message", function \(_message: unknown\)/);
assert.match(entry, /worker\.on\("exit", function \(_code: number\)/);
assert.match(
  entry,
  /const parent: import\('electron'\)\.ParentPort = UtilityProcessRuntime\.parentPort/,
);
assert.match(
  entry,
  /parent\.on\("message", function \(event: import\('electron'\)\.MessageEvent\)/,
);
assert.doesNotMatch(entry, /\bany\b|unsafeCast|gamecarry/i);

process.stdout.write('Electron Haxe bridge and IPC output is exact.\n');
