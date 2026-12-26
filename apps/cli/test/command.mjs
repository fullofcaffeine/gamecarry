// Starts GameCarry as a person does: with the command `gamecarry` of the folder
// that ships, and not with Node and the name of the program file.
import { fileURLToPath } from 'node:url';
import { join } from 'node:path';

/** The folder that the build makes: the two launchers and the program. */
export const COMMAND_FOLDER = fileURLToPath(
  new URL('../dist/bin', import.meta.url),
);
export const PROGRAM = join(COMMAND_FOLDER, 'gamecarry.cjs');
/** The files that a person needs to copy the command to another folder. */
export const COMMAND_FILES = ['gamecarry', 'gamecarry.cmd', 'gamecarry.cjs'];

const windows = process.platform === 'win32';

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
