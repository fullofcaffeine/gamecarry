// Starts GameCarry as a person does: with the command `gamecarry` of the folder
// that ships, and not with Node and the name of the program file.
import { fileURLToPath } from 'node:url';
import { delimiter, dirname, join } from 'node:path';

/** The folder that the build makes: the two launchers and the program. */
export const COMMAND_FOLDER = fileURLToPath(
  new URL('../dist/bin', import.meta.url),
);
export const PROGRAM = join(COMMAND_FOLDER, 'gamecarry.cjs');
/** The files that a person needs to copy the command to another folder. */
export const COMMAND_FILES = ['gamecarry', 'gamecarry.cmd', 'gamecarry.cjs'];

const windows = process.platform === 'win32';

/**
 * The environment for a start of the command: the Node that runs the test is
 * the first `node` of the search path. So a test gives the same result when
 * another Node is earlier in the search path of the computer.
 *
 * Windows can name the variable `Path`. The result has the one name `PATH`,
 * so a caller can replace the search path with the same name.
 */
export function commandEnvironment(base = process.env) {
  const { PATH = '', ...rest } = Object.fromEntries(
    Object.entries(base).map(([name, value]) => [
      /^path$/i.test(name) ? 'PATH' : name,
      value,
    ]),
  );
  return { ...rest, PATH: [dirname(process.execPath), PATH].join(delimiter) };
}

/**
 * Returns what `spawn` needs to start `gamecarry` of `folder` with `args`.
 *
 * macOS and Linux start the shell launcher directly. Node refuses to start a
 * `.cmd` file directly, so Windows gets the line that the command prompt runs
 * when a person types the command. Each part is in quotation marks, as a person
 * writes a path with spaces. A quotation mark has no place in a Windows name,
 * so a part that contains one is refused and not escaped.
 *
 * With `verbatim`, the parts are the exact text of a person, quotation marks
 * included. Only Windows has such a line.
 */
export function command(args, { folder = COMMAND_FOLDER, verbatim } = {}) {
  if (!windows) {
    if (verbatim) throw new Error('only Windows has a verbatim command line');
    return { file: join(folder, 'gamecarry'), args, options: {} };
  }
  const quoted = (part) => {
    if (part.includes('"')) throw new Error(`quotation mark in: ${part}`);
    return `"${part}"`;
  };
  const parts = verbatim ? args : args.map(quoted);
  const line = [quoted(join(folder, 'gamecarry.cmd')), ...parts].join(' ');
  return {
    file: process.env.ComSpec ?? 'cmd.exe',
    // /d: no AutoRun commands. /s /c "<line>": run the line between the first
    // and the last quotation mark without a change.
    args: ['/d', '/s', '/c', `"${line}"`],
    options: { windowsVerbatimArguments: true },
  };
}
