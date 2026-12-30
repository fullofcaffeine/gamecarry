// Files of Node.js in the place of the files of a phone, and invented ZIP files.
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import {
  closeSync,
  existsSync,
  fstatSync,
  mkdirSync,
  mkdtempSync,
  openSync,
  readSync,
  readdirSync,
  renameSync,
  rmSync,
  statSync,
  unlinkSync,
  writeSync,
} from 'node:fs';
import { createHash } from 'node:crypto';
import { tmpdir } from 'node:os';
import { basename, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { crc32, inflateRawSync } from 'node:zlib';

export { extraField, localHeader, makeZip } from './zip-fixture.mjs';
import { CoreRunner } from '../runtime-gen/core/gamecarry/mobile/core/test/CoreRunner.js';

/**
 * The native module of the application, written with Node.js. The tests in
 * Kotlin and `codec.test.mjs` check the real one against the same cases.
 */
const sha256 = (bytes) =>
  `sha256:${createHash('sha256').update(bytes).digest('hex')}`;
const nativeByteWork = (phone) => ({
  textDigest: sha256,
  openDigest() {
    const digest = createHash('sha256');
    return {
      update: (bytes) => void digest.update(bytes),
      finish: () => `sha256:${digest.digest('hex')}`,
    };
  },
  openEntry(method, limitBytes, keepContent) {
    phone.openEntries++;
    const parts = [];
    let content;
    return {
      write: (bytes) => (parts.push(Buffer.from(bytes)), 1),
      resume: () => 0,
      finish() {
        content = Buffer.concat(parts);
        if (method === 8) {
          try {
            const { buffer, engine } = inflateRawSync(content, {
              info: true,
              maxOutputLength: limitBytes + 1,
            });
            if (engine.bytesWritten !== content.length) return null;
            content = buffer;
          } catch {
            return null;
          }
        }
        return content.length > limitBytes ? null : sha256(content);
      },
      sizeBytes: () => content.length,
      crc32: () => crc32(content) | 0,
      content: () => (keepContent ? content : null),
      close() {
        phone.openEntries--;
      },
    };
  },
});

/** The storage of one phone. It continues to exist when the application stops. */
export class Phone {
  constructor(t) {
    this.root = mkdtempSync(join(tmpdir(), 'gamecarry phone ü '));
    t.after(() => {
      this.stopApplication();
      rmSync(this.root, { recursive: true, force: true });
    });
    this.selected = '';
    this.open = new Set();
    this.openEntries = 0;
    this.calls = 0;
    /** The number of the file action that fails. With `full`, each later write fails too. */
    this.failAt = 0;
    this.full = false;
    this.killed = undefined;
    /** Changes the bytes that the storage keeps. */
    this.damage = (bytes) => bytes;
    this.startApplication();
  }

  path(...names) {
    return join(this.root, ...names);
  }

  startApplication() {
    this.failAt = 0;
    this.full = false;
    const count = (isWrite) => {
      this.calls++;
      if (
        this.calls === this.failAt ||
        (this.full && isWrite && this.calls > this.failAt)
      )
        throw new Error(`EIO: ${this.root}`);
    };
    const file = (fd) => ({
      size: () => fstatSync(fd).size,
      read: (position, length) => {
        count(false);
        const bytes = new Uint8Array(length);
        return bytes.subarray(0, readSync(fd, bytes, 0, length, position));
      },
      append: (bytes) => {
        count(true);
        writeSync(fd, this.damage(bytes));
      },
      close: () => {
        this.open.delete(fd);
        closeSync(fd);
      },
    });
    const opened = (path, flags) => {
      count(flags !== 'r');
      const fd = openSync(path, flags);
      this.open.add(fd);
      return file(fd);
    };
    const path = (names) => this.path(...names);
    this.core = new CoreRunner(
      {
        makeFolder: (names) => {
          count(true);
          mkdirSync(path(names), { recursive: true });
        },
        removeFolder: (names) => {
          count(false);
          rmSync(path(names), { recursive: true, force: true });
        },
        exists: (names) => existsSync(path(names)),
        list: (names) => {
          count(false);
          return readdirSync(path(names), { withFileTypes: true })
            .filter((entry) => entry.isFile())
            .map(({ name }) => ({
              name,
              sizeBytes: statSync(this.path(...names, name)).size,
            }));
        },
        uri: (names) => pathToFileURL(path(names)).href,
        create: (names) => opened(path(names), 'wx'),
        openRead: (uri) => opened(fileURLToPath(uri), 'r'),
        move: (from, to) => {
          count(true);
          if (existsSync(path(to))) throw new Error('exists');
          renameSync(path(from), path(to));
        },
        remove: (names) => unlinkSync(path(names)),
        availableBytes: () => (this.full ? 0 : 1e12),
      },
      {
        select: async () => ({
          canceled: false,
          assets: [
            {
              name: basename(this.selected),
              uri: pathToFileURL(this.selected).href,
            },
          ],
        }),
        inspect: () => ({ exists: true, size: statSync(this.selected).size }),
      },
      // An error in a later turn is an application that stops.
      (next) =>
        setImmediate(() => {
          try {
            next();
          } catch (error) {
            this.killed?.(error);
          }
        }),
      process.env.GAMECARRY_TEST_CODEC === 'native'
        ? nativeByteWork(this)
        : null,
    );
  }

  /** The system closes the files, and nothing else happens. */
  stopApplication() {
    for (const fd of this.open) closeSync(fd);
    this.open.clear();
    this.openEntries = 0;
  }

  /** Runs one action that the test stops as if the application stopped. */
  async kill(action) {
    await new Promise((resolve, reject) => {
      this.killed = resolve;
      // The first turn runs in the call itself.
      const running = (async () => action())();
      running.then(
        () => reject(new Error('The action was complete too early.')),
        resolve,
      );
    });
    this.stopApplication();
    this.startApplication();
  }
}

/**
 * Two complete ZIP files in one. The end record names the list of `first`, and
 * the marks of ZIP64 name the list of `second`.
 */
export function twoLists(first, second) {
  const listAt = (file) => file.readUInt32LE(file.length - 6);
  const end = Buffer.from(second.subarray(second.length - 22));
  const count = end.readUInt16LE(10);
  const own = Buffer.from(second.subarray(0, second.length - 22));
  // Each position of the second file moves behind the first list.
  const start = first.length - 22;
  for (let line = listAt(second), rest = count; rest > 0; rest--) {
    own.writeUInt32LE(own.readUInt32LE(line + 42) + start, line + 42);
    line +=
      46 +
      own.readUInt16LE(line + 28) +
      own.readUInt16LE(line + 30) +
      own.readUInt16LE(line + 32);
  }
  const record = Buffer.alloc(56);
  record.writeUInt32LE(0x06064b50, 0);
  record.writeUInt32LE(44, 4);
  record.writeUInt32LE(count, 24);
  record.writeUInt32LE(count, 32);
  record.writeUInt32LE(end.readUInt32LE(12), 40);
  record.writeUInt32LE(start + listAt(second), 48);
  const locator = Buffer.alloc(20);
  locator.writeUInt32LE(0x07064b50, 0);
  locator.writeUInt32LE(start + own.length, 8);
  locator.writeUInt32LE(1, 16);
  return Buffer.concat([
    first.subarray(0, start),
    own,
    record,
    locator,
    first.subarray(start),
  ]);
}

/** Reads the entries of a good ZIP file with code of Node.js only. */
export function readList(bytes) {
  const entries = [];
  let at = bytes.readUInt32LE(bytes.length - 6);
  for (let count = bytes.readUInt16LE(bytes.length - 12); count > 0; count--) {
    const length = bytes.readUInt16LE(at + 28);
    const name = bytes.toString('utf8', at + 46, at + 46 + length);
    const start = bytes.readUInt32LE(at + 42);
    const data =
      start +
      30 +
      bytes.readUInt16LE(start + 26) +
      bytes.readUInt16LE(start + 28);
    const packed = bytes.subarray(data, data + bytes.readUInt32LE(at + 20));
    const method = bytes.readUInt16LE(at + 10);
    entries.push({
      name,
      content: method === 0 ? packed : inflateRawSync(packed),
    });
    at += 46 + length + bytes.readUInt16LE(at + 30);
  }
  return entries;
}

export function unix(entry) {
  return { ...entry, system: 3, attributes: 0x81a4 };
}

const FRONT_TO_BACK = fileURLToPath(
  new URL('../../cli/test/FrontToBack.java', import.meta.url),
);

/** The answer of a program from Java that never uses the list at the end. */
export function startJava(bytes) {
  const child = spawn('java', [FRONT_TO_BACK]);
  let stdout = '';
  let stderr = '';
  child.stdout.setEncoding('utf8').on('data', (text) => (stdout += text));
  child.stderr.setEncoding('utf8').on('data', (text) => (stderr += text));
  // Java stops early for a wrong file. Its own answer is the result then.
  child.stdin.on('error', () => {});
  child.stdin.end(bytes);
  return new Promise((resolve, reject) => {
    child.on('error', reject);
    child.on('close', (code) => resolve({ code, stdout, stderr }));
  });
}

/** Digests and names in the order that Java finds them. */
export async function java(bytes) {
  const read = await startJava(bytes);
  assert.equal(read.code, 0, read.stderr);
  return read.stdout.trim().split(/\r?\n/);
}
