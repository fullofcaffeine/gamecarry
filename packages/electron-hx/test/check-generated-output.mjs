import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const entry = await readFile(
  new URL('../src-gen/electronhx/test/BuildMain.ts', import.meta.url),
  'utf8',
);

assert.match(entry, /import \{contextBridge\} from "electron"/);
assert.match(
  entry,
  /contextBridge\.exposeInMainWorld\("electronHxProof", \{"schemaVersion": "electron-hx\.context-bridge-proof@1", "ready": true\}\)/,
);
assert.doesNotMatch(entry, /ipcRenderer|\bany\b|unsafeCast|gamecarry/i);

process.stdout.write('Electron Haxe context-bridge output is exact.\n');
