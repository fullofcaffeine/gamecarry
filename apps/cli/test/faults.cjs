'use strict';
// Loaded into the real program with `node --require`. Each fault happens at one
// fixed point of the work, so a test needs no timing and no special disk.
const fs = require('node:fs');

const fault = process.env.GAMECARRY_TEST_FAULT;
const isBackupPartial = (path) => String(path).endsWith('.gpb.partial');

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

/** Runs `action` once, when the program has created the backup's own partial. */
function whenPartialExists(action) {
  const open = fs.open;
  let pending = true;
  fs.open = (path, ...rest) => {
    const callback = rest.pop();
    open(path, ...rest, (error, handle) => {
      if (pending && error === null && isBackupPartial(path)) {
        pending = false;
        action();
      }
      callback(error, handle);
    });
  };
}

switch (fault) {
  case 'noHardLinks':
    linkFails(() => true, 'EPERM');
    break;
  case 'finalNameFails':
    linkFails((target) => target.endsWith('.gpb'), 'EIO');
    break;
  case 'worldChanges':
    whenPartialExists(() =>
      fs.appendFileSync(process.env.GAMECARRY_TEST_FILE, 'changed'),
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
