import { createRequire } from 'node:module';
import path from 'node:path';

/**
 * Returns the command and arguments that start the pinned Haxe compiler.
 *
 * On Windows, `haxe` is a `.cmd` file, and Node does not start such a file
 * without a shell. A shell would interpret special characters in arguments.
 * This function starts the same Lix program with Node instead. Other systems
 * keep the plain `haxe` command.
 */
export function haxeCommand(args) {
  if (process.platform !== 'win32') return ['haxe', args];
  const lix = createRequire(import.meta.url).resolve('lix/package.json');
  return [
    process.execPath,
    [path.join(path.dirname(lix), 'bin', 'haxeshim.js'), ...args],
  ];
}
