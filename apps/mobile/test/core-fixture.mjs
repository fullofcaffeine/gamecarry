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
  renameSync,
  rmSync,
  statSync,
  unlinkSync,
  writeSync,
} from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { crc32, deflateRawSync, inflateRawSync } from 'node:zlib';

import { CoreRunner } from '../runtime-gen/core/gamecarry/mobile/core/test/CoreRunner.js';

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
    );
  }

  /** The system closes the files, and nothing else happens. */
  stopApplication() {
    for (const fd of this.open) closeSync(fd);
    this.open.clear();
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

/** One extra field of a ZIP entry. */
export function extraField(id, content) {
  const head = Buffer.alloc(4);
  head.writeUInt16LE(id, 0);
  head.writeUInt16LE(content.length, 2);
  return Buffer.concat([head, content]);
}

function commonFields(facts, name, extra) {
  const bytes = Buffer.alloc(26);
  bytes.writeUInt16LE(20, 0);
  bytes.writeUInt16LE(facts.flags, 2);
  bytes.writeUInt16LE(facts.method, 4);
  bytes.writeUInt32LE(facts.crc, 10);
  bytes.writeUInt32LE(facts.packedSize, 14);
  bytes.writeUInt32LE(facts.size, 18);
  bytes.writeUInt16LE(name.length, 22);
  bytes.writeUInt16LE(extra.length, 24);
  return bytes;
}

/** The bytes in front of a content. */
export function localHeader(facts, name, extra = Buffer.alloc(0)) {
  const mark = Buffer.from('PK\x03\x04', 'latin1');
  return Buffer.concat([mark, commonFields(facts, name, extra), name, extra]);
}

/**
 * Makes a ZIP file from a list, also a wrong one. Each entry has a name and a
 * content, and it can replace each fact in the list. `local` replaces facts in
 * its local header only. An entry with an `offset` is only in the list.
 *
 * `order` has the places of the entries in the file, when they are not in the
 * order of the list. `gap` is between the list and the end record.
 */
export function makeZip(
  entries,
  { prefix = Buffer.alloc(0), gap = Buffer.alloc(0), order } = {},
) {
  const parts = [prefix];
  let at = prefix.length;
  const all = entries.map((entry) => {
    const content = Buffer.from(entry.content ?? '');
    const method = entry.method ?? (content.length > 0 ? 8 : 0);
    const packed =
      entry.packed ?? (method === 8 ? deflateRawSync(content) : content);
    return {
      flags: 0x800 | (entry.descriptor ? 8 : 0),
      crc: crc32(content),
      size: content.length,
      packedSize: packed.length,
      attributes: 0,
      system: 0,
      extra: Buffer.alloc(0),
      ...entry,
      method,
      packed,
      name: Buffer.from(entry.name),
    };
  });
  for (const place of order ?? all.keys()) {
    const facts = all[place];
    if (facts.offset !== undefined) continue;
    facts.offset = at;
    const unknown = facts.descriptor ? { crc: 0, packedSize: 0, size: 0 } : {};
    const written = [
      localHeader(
        { ...facts, ...unknown, ...facts.local },
        Buffer.from(facts.localName ?? facts.name),
        facts.localExtra,
      ),
      facts.packed,
    ];
    if (facts.descriptor) {
      const values = Buffer.alloc(12);
      values.writeUInt32LE(facts.crc, 0);
      values.writeUInt32LE(facts.packedSize, 4);
      values.writeUInt32LE(facts.size, 8);
      if (facts.descriptor !== 'without a mark')
        written.push(Buffer.from('PK\x07\x08', 'latin1'));
      written.push(values);
    }
    for (const part of written) at += part.length;
    parts.push(...written);
  }
  const list = all.map((facts) => {
    const line = Buffer.alloc(46);
    line.writeUInt32LE(0x02014b50, 0);
    line.writeUInt16LE((facts.system << 8) | 20, 4);
    commonFields(facts, facts.name, facts.extra).copy(line, 6);
    line.writeUInt32LE((facts.attributes * 65536 + (facts.dos ?? 0)) >>> 0, 38);
    line.writeUInt32LE(facts.offset, 42);
    return Buffer.concat([line, facts.name, facts.extra]);
  });
  const bytes = Buffer.concat(list);
  const end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50, 0);
  end.writeUInt16LE(entries.length, 8);
  end.writeUInt16LE(entries.length, 10);
  end.writeUInt32LE(bytes.length, 12);
  end.writeUInt32LE(at, 16);
  return Buffer.concat([...parts, bytes, gap, end]);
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
