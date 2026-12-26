// A MOCK game for tests. It is not Minecraft, and its database is not LevelDB.
//
// Why: a test needs a program that changes a world while GameCarry reads it,
// and that later says if it can open the returned folder. Minecraft cannot run
// in an automated test.
//
// What: the mock uses the file and folder names of a Bedrock world. The content
// of `level.dat` and of each file in `db` is an invented format. A real game
// cannot open these files, and the mock cannot open a real world.
//
// How: the mock runs as its own process, so its file handles are not the file
// handles of the test or of GameCarry. `checkMockWorld` uses no GameCarry code.
// So GameCarry cannot make its own mistake look correct here.

import { createHash } from 'node:crypto';
import {
  closeSync,
  mkdirSync,
  openSync,
  readFileSync,
  readdirSync,
  renameSync,
  rmSync,
  writeFileSync,
  writeSync,
} from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const START = 'mock world';
const sha256 = (content) => createHash('sha256').update(content).digest('hex');
const numbered = (number) => String(number).padStart(6, '0');

/** The same seed always gives the same numbers (the mulberry32 algorithm). */
export function seededRandom(seed) {
  let state = seed >>> 0;
  const next = () => {
    state = (state + 0x6d2b79f5) >>> 0;
    let mixed = Math.imul(state ^ (state >>> 15), state | 1);
    mixed ^= mixed + Math.imul(mixed ^ (mixed >>> 7), mixed | 61);
    return ((mixed ^ (mixed >>> 14)) >>> 0) / 2 ** 32;
  };
  const whole = (from, to) => from + Math.floor(next() * (to - from + 1));
  return {
    whole,
    pick: (values) => values[whole(0, values.length - 1)],
    // `Buffer.from({ length }, fill)` ignores `fill` and gives only zeros.
    bytes: (length) => Buffer.alloc(length).map(() => whole(0, 255)),
  };
}

/**
 * On Windows, a file that another program uses can refuse a change for a moment.
 * So the mock tries again for about two seconds. Then the error is permanent.
 */
function whenFree(path, change) {
  for (let attempt = 1; ; attempt++)
    try {
      return change();
    } catch (error) {
      if (!['EPERM', 'EACCES', 'EBUSY'].includes(error.code)) throw error;
      if (attempt === 200)
        throw new Error(
          `The mock game could not use ${path} after ${attempt} attempts ` +
            `(${error.code}).`,
          { cause: error },
        );
      Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 10);
    }
}

const remove = (path) => whenFree(path, () => rmSync(path));

const put = (folder, path, content) => {
  const target = join(folder, ...path.split('/'));
  mkdirSync(dirname(target), { recursive: true });
  // A second attempt writes the complete file again.
  whenFree(target, () => writeFileSync(target, content));
};

/** `level.dat`: two numbers of four bytes, and then text of the mock. */
function writeLevel(folder, save, chain) {
  const body = Buffer.from(JSON.stringify({ mock: true, save, chain }));
  const head = Buffer.alloc(8);
  head.writeUInt32LE(10, 0);
  head.writeUInt32LE(body.length, 4);
  put(folder, 'level.dat', Buffer.concat([head, body]));
}

/** Writes a new list of the database files, and then lets CURRENT name it. */
function writeDatabaseList(folder, list) {
  const name = `MANIFEST-${numbered(list.journal + 1)}`;
  put(folder, `db/${name}`, JSON.stringify(list));
  put(folder, 'db/CURRENT.tmp', `${name}\n`);
  const current = join(folder, 'db/CURRENT');
  whenFree(current, () => renameSync(`${current}.tmp`, current));
}

/** Creates a closed world with no save. `plan` comes from the seed of the test. */
export function createMockWorld(folder, plan) {
  const random = seededRandom(plan.contentSeed);
  const tables = plan.tableSizes.map((size, index) => {
    const content = plan.repetitive
      ? Buffer.alloc(size, `mock table ${index} `)
      : random.bytes(size);
    const file = `${numbered(index + 1)}.ldb`;
    put(folder, `db/${file}`, content);
    return { file, sha256: sha256(content) };
  });
  const journal = tables.length + 1;
  put(folder, `db/${numbered(journal)}.log`, '');
  // A closed LevelDB folder keeps this empty file, so the mock has it too.
  put(folder, 'db/LOCK', '');
  writeDatabaseList(folder, { tables, journal, save: 0, chain: START });
  writeLevel(folder, 0, START);
  put(folder, 'levelname.txt', plan.name);
  put(folder, 'world_icon.jpeg', random.bytes(plan.iconSize));

  for (const kind of ['behavior', 'resource']) {
    const packs = plan.packs.filter((pack) => pack.kind === kind);
    for (const pack of packs) {
      const version = [1, 0, 0];
      const manifest = {
        format_version: 2,
        header: {
          name: pack.folder,
          description: 'A pack of the mock game',
          uuid: pack.uuid,
          version,
          min_engine_version: [1, 21, 0],
        },
        modules: [
          {
            type: kind === 'behavior' ? 'data' : 'resources',
            uuid: pack.moduleUuid,
            version,
          },
        ],
      };
      const root = `${kind}_packs/${pack.folder}`;
      put(folder, `${root}/manifest.json`, JSON.stringify(manifest));
      put(folder, `${root}/texts/${pack.textFile}`, pack.folder);
    }
    const used = packs.map(({ uuid }) => ({
      pack_id: uuid,
      version: [1, 0, 0],
    }));
    put(folder, `world_${kind}_packs.json`, JSON.stringify(used));
  }
  if (plan.emptyFolder) mkdirSync(join(folder, 'db', 'lost'));
}

/**
 * The mock's own answer to "can I open this folder?". It throws if not.
 *
 * This rule is strict: the newest save must be complete in `db` and in
 * `level.dat`. Nobody has checked how strict the real game is.
 */
export function checkMockWorld(folder) {
  const read = (path) => readFileSync(join(folder, ...path.split('/')));
  const demand = (fact, message) => {
    if (!fact) throw new Error(`The mock cannot open this world: ${message}`);
  };
  const current = read('db/CURRENT').toString();
  demand(/^MANIFEST-\d{6}\n$/.test(current), 'CURRENT names no list');
  const list = JSON.parse(read(`db/${current.trim()}`));
  for (const table of list.tables)
    demand(
      sha256(read(`db/${table.file}`)) === table.sha256,
      `${table.file} has wrong content`,
    );

  let { save: saved, chain } = list;
  const lines = read(`db/${numbered(list.journal)}.log`)
    .toString()
    .split('\n');
  demand(lines.pop() === '', 'the last record of the journal is not complete');
  for (const line of lines) {
    const record = JSON.parse(line);
    demand(record.previous === chain, 'a record of the journal is missing');
    demand(record.save === saved + 1, 'the saves are not in order');
    saved = record.save;
    chain = sha256(line);
  }

  const level = read('level.dat');
  demand(level.readUInt32LE(4) === level.length - 8, 'level.dat is not whole');
  const named = JSON.parse(level.subarray(8));
  demand(named.mock === true, 'level.dat is not from the mock');
  demand(
    named.save === saved && named.chain === chain,
    `level.dat is at save ${named.save} and the database at save ${saved}`,
  );

  demand(read('levelname.txt').length > 0, 'the world has no name');
  for (const kind of ['behavior', 'resource']) {
    const used = JSON.parse(read(`world_${kind}_packs.json`));
    let folders = [];
    if (used.length > 0) folders = readdirSync(join(folder, `${kind}_packs`));
    const present = folders.map((name) => {
      const path = `${kind}_packs/${name}/manifest.json`;
      return JSON.parse(read(path)).header.uuid;
    });
    for (const { pack_id } of used)
      demand(present.includes(pack_id), `the pack ${pack_id} is missing`);
  }
  return { list, saved, chain, name: read('levelname.txt').toString() };
}

/** One open world. The journal stays open between saves, as in a database. */
class OpenMockWorld {
  constructor(folder, { lock }) {
    this.folder = folder;
    this.lock = lock;
    Object.assign(this, checkMockWorld(folder));
    if (lock) put(folder, 'world.lock', 'mock');
    this.openJournal();
  }

  journalPath = () =>
    join(this.folder, `db/${numbered(this.list.journal)}.log`);

  openJournal() {
    const path = this.journalPath();
    this.journal = whenFree(path, () => openSync(path, 'a'));
  }

  /** First the journal, then `level.dat`. `half` stops between the two. */
  save({ data, compact = false, half = false }) {
    const record = { save: this.saved + 1, previous: this.chain, data };
    const line = JSON.stringify(record);
    writeSync(this.journal, `${line}\n`);
    this.saved = record.save;
    this.chain = sha256(line);
    if (half) return;
    if (compact) this.compact();
    writeLevel(this.folder, this.saved, this.chain);
  }

  /** Moves the journal into a table and starts a new one, as a database does. */
  compact() {
    const { list } = this;
    closeSync(this.journal);
    const old = this.journalPath();
    const content = whenFree(old, () => readFileSync(old));
    const file = `${numbered(list.journal + 2)}.ldb`;
    put(this.folder, `db/${file}`, content);
    this.list = {
      tables: [...list.tables, { file, sha256: sha256(content) }],
      journal: list.journal + 3,
      save: this.saved,
      chain: this.chain,
    };
    this.openJournal();
    writeDatabaseList(this.folder, this.list);
    remove(old);
    const oldList = `db/MANIFEST-${numbered(list.journal + 1)}`;
    remove(join(this.folder, oldList));
  }

  close() {
    closeSync(this.journal);
    if (this.lock) remove(join(this.folder, 'world.lock'));
  }
}

/** The mock as a process: it does one request of the test after another. */
function serve() {
  let world = null;
  let timer = null;
  let failure = null;
  const work = {
    open({ folder, lock = false }) {
      world = new OpenMockWorld(folder, { lock });
      return { saved: world.saved, name: world.name };
    },
    save: (request) => world.save(request),
    /**
     * Saves again and again, and asks nobody. A save runs to its end before
     * the process does anything else, so two saves, or a save and `close`, never
     * overlap. A failed save ends the row, and `close` reports it to the test.
     */
    keepSaving({ data, everyMs }) {
      timer = setInterval(() => {
        try {
          world.save({ data });
        } catch (error) {
          clearInterval(timer);
          failure = error;
        }
      }, everyMs);
    },
    close() {
      clearInterval(timer);
      world.close();
      world = null;
      if (failure) throw failure;
    },
  };
  process.on('message', ({ id, name, request }) => {
    try {
      process.send({ id, value: work[name](request) });
    } catch (error) {
      process.send({ id, error: error.message });
    }
  });
}

if (process.argv[1] === fileURLToPath(import.meta.url) && process.send) serve();
