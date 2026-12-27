// Files of Node.js in the place of the files of a phone, and invented ZIP files.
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
import { crc32, deflateRawSync } from 'node:zlib';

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
        writeSync(fd, bytes);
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

/**
 * Makes a ZIP file from a list, also a wrong one. Each entry has a name and a
 * content, and it can replace each fact in the list or in its local header.
 */
export function makeZip(entries, { prefix = Buffer.alloc(0) } = {}) {
  const parts = [prefix];
  const list = [];
  let at = prefix.length;
  for (const entry of entries) {
    const name = Buffer.from(entry.name);
    const content = Buffer.from(entry.content ?? '');
    const method = entry.method ?? (content.length > 0 ? 8 : 0);
    const packed =
      entry.packed ?? (method === 8 ? deflateRawSync(content) : content);
    const facts = {
      flags: 0x800,
      crc: crc32(content),
      size: content.length,
      offset: at,
      attributes: 0,
      system: 0,
      ...entry,
    };
    const common = Buffer.alloc(26);
    common.writeUInt16LE(20, 0);
    common.writeUInt16LE(facts.flags, 2);
    common.writeUInt16LE(method, 4);
    common.writeUInt32LE(facts.crc, 10);
    common.writeUInt32LE(packed.length, 14);
    common.writeUInt32LE(facts.size, 18);
    common.writeUInt16LE(name.length, 22);
    const central = Buffer.alloc(46);
    central.writeUInt32LE(0x02014b50, 0);
    central.writeUInt16LE((facts.system << 8) | 20, 4);
    common.copy(central, 6);
    central.writeUInt32LE((facts.attributes * 65536) >>> 0, 38);
    central.writeUInt32LE(facts.offset, 42);
    list.push(central, name);
    if (facts.offset === at) {
      const mark = Buffer.alloc(4);
      mark.writeUInt32LE(0x04034b50, 0);
      const local = [mark, common, Buffer.from(entry.localName ?? name)];
      parts.push(...local, packed);
      at += 30 + name.length + packed.length;
    }
  }
  const bytes = Buffer.concat(list);
  const end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50, 0);
  end.writeUInt16LE(entries.length, 8);
  end.writeUInt16LE(entries.length, 10);
  end.writeUInt32LE(bytes.length, 12);
  end.writeUInt32LE(at, 16);
  return Buffer.concat([...parts, bytes, end]);
}
