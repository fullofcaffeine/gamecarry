'use strict';
// Loaded into the real program with `node --require`. Each fault happens at one
// fixed point of the work, so a test needs no timing and no special disk.
const fs = require('node:fs');

const fault = process.env.GAMECARRY_TEST_FAULT;
const isResultPartial = (path) =>
  /\.(gpb|mcworld)\.partial$/.test(String(path));

function linkFails(applies, code) {
  const link = fs.link;
  fs.link = (source, target, callback) =>
    applies(String(target))
      ? process.nextTick(
          callback,
          Object.assign(new Error('test fault'), { code }),
        )
      : link(source, target, callback);
}

/** Progress is for a terminal only, and a test has none on every system. */
function pretendTerminal() {
  require('node:tty').isatty = () => true;
}

/** Runs `action` once, when the program has created its own unfinished file. */
function whenPartialExists(action) {
  const open = fs.open;
  let pending = true;
  fs.open = (path, ...rest) => {
    const callback = rest.pop();
    open(path, ...rest, (error, handle) => {
      if (pending && error === null && isResultPartial(path)) {
        pending = false;
        action(handle);
      }
      callback(error, handle);
    });
  };
}

/**
 * Holds the program just before it opens one file for the `count`-th time, and
 * tells the test. The program continues when the test answers. So a test can
 * change the world at this point with certainty, and no test waits for a time.
 */
function askBeforeOpening(file, count) {
  const open = fs.open;
  let opened = 0;
  fs.open = (path, ...rest) => {
    if (String(path) !== file || ++opened !== count) return open(path, ...rest);
    process.once('message', () => {
      process.disconnect();
      open(path, ...rest);
    });
    process.send('before opening');
  };
}

/** Changes what the disk does with the `count`-th block of the unfinished file. */
function whenBlockIsWritten(count, block) {
  const write = fs.write;
  whenPartialExists((partial) => {
    let written = 0;
    fs.write = (handle, ...rest) =>
      handle === partial && ++written === count
        ? block(write, handle, ...rest)
        : write(handle, ...rest);
  });
}

/**
 * The disk reports no error, but one byte is wrong. A ZIP file starts with the
 * header of the first file, then its content, then the record after the content.
 */
function writesWrongByte(count) {
  whenBlockIsWritten(count, (write, handle, buffer, ...rest) => {
    const wrong = Buffer.from(buffer);
    wrong[0] ^= 0xff;
    write(handle, wrong, ...rest);
  });
}

/** One folder has no file number, as on some network disks. */
function noFileNumber(folder) {
  const statSync = fs.statSync;
  fs.statSync = (path, options) => {
    const stats = statSync(path, options);
    if (fs.realpathSync.native(path) === folder)
      stats.ino = typeof stats.ino === 'bigint' ? 0n : 0;
    return stats;
  };
}

switch (fault) {
  case 'noFileNumber':
    noFileNumber(process.env.GAMECARRY_TEST_FILE);
    break;
  case 'noHardLinks':
    linkFails(() => true, 'EPERM');
    break;
  case 'finalNameFails':
    linkFails((target) => /\.(gpb|mcworld)$/.test(target), 'EIO');
    break;
  case 'worldChanges':
    whenPartialExists(() =>
      fs.appendFileSync(process.env.GAMECARRY_TEST_FILE, 'changed'),
    );
    break;
  case 'diskFull':
    whenBlockIsWritten(3, (_write, _handle, ...rest) =>
      process.nextTick(
        rest.pop(),
        Object.assign(new Error('test fault'), { code: 'ENOSPC' }),
      ),
    );
    break;
  case 'wrongContent':
    writesWrongByte(2);
    break;
  case 'wrongStructure':
    writesWrongByte(3);
    break;
  case 'askBeforeOpening':
    askBeforeOpening(
      process.env.GAMECARRY_TEST_FILE,
      Number(process.env.GAMECARRY_TEST_COUNT),
    );
    break;
  case 'interrupt':
    whenPartialExists(() => process.emit('SIGINT'));
    break;
  case 'interruptTwice':
    whenPartialExists(() => {
      process.emit('SIGINT');
      process.emit('SIGINT');
    });
    break;
  case 'terminal':
    pretendTerminal();
    break;
  case 'terminalInterrupt':
    pretendTerminal();
    whenPartialExists(() => process.emit('SIGINT'));
    break;
  default:
    throw new Error(`unknown test fault: ${fault}`);
}
