// Makes dist/bin, the folder that ships. It joins the compiled modules into the
// one program file, gamecarry.cjs, and writes the notices of all libraries in it.
// It also copies the two launchers, so that a person types `gamecarry`.
//
// No library is listed here by hand. esbuild says which files are in the program.
// For compiled Haxe, the source maps say which Haxe files each one comes from,
// and the pinned Haxe tools say which library holds that file. A file without a
// known library, or a library without a license text, stops the build.
import { execFileSync } from 'node:child_process';
import { chmodSync, existsSync, readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { basename, dirname, join, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

import { build } from 'esbuild';

const here = dirname(fileURLToPath(import.meta.url));
const repository = resolve(here, '../..');
const program = 'dist/bin/gamecarry.cjs';
const text = (path) => readFileSync(path, 'utf8').replaceAll('\r\n', '\n');
const json = (path) => JSON.parse(text(path));

const { metafile } = await build({
  absWorkingDir: here,
  entryPoints: ['dist/index.js'],
  bundle: true,
  platform: 'node',
  target: 'node22',
  format: 'cjs',
  outfile: program,
  metafile: true,
  logLevel: 'info',
});

/** Runs a Haxe tool of this repository without a shell, also on Windows. */
const lix = dirname(
  createRequire(join(repository, 'package.json')).resolve('lix/package.json'),
);
const haxeTool = (name, ...args) =>
  execFileSync(process.execPath, [join(lix, 'bin', name), ...args], {
    cwd: here,
    encoding: 'utf8',
  });

const hxml = text(join(here, 'build.hxml'));
const values = (option) =>
  [...hxml.matchAll(new RegExp(`^${option} (.+)$`, 'gm'))].map(([, value]) =>
    value.trim(),
  );
const ownSources = values('-cp').map((path) => resolve(here, path));
const haxeLibraries = haxeTool('haxelibshim.js', 'path', ...values('-lib'))
  .split(/\r?\n/)
  .filter((line) => line !== '' && !line.startsWith('-'))
  .map((path) => resolve(path));
const standardLibrary = haxeTool(
  'haxeshim.js',
  '--cmd',
  'node -p process.env.HAXE_STD_PATH',
).trim();

/** The nearest folder above `path` that has the package description. */
function packageFolder(path, description) {
  for (let folder = path; ; folder = dirname(folder)) {
    if (existsSync(join(folder, description))) return folder;
    if (folder === dirname(folder))
      throw new Error(`No ${description} above ${path}`);
  }
}

function describe(folder, description) {
  const { name, version, license } = json(join(folder, description));
  const file = ['LICENSE', 'LICENSE.md', 'LICENSE.txt'].find((candidate) =>
    existsSync(join(folder, candidate)),
  );
  if (!license || !file) throw new Error(`${name} has no license text`);
  return {
    title: `${name} ${version} (${license})`,
    terms: text(join(folder, file)).trim(),
  };
}

function describeStandardLibrary() {
  // The same file also has the license of the compiler, which is not included.
  const terms = text(join(standardLibrary, '..', 'LICENSE.txt')).match(
    /The Haxe Standard Library MIT License :\n-+\n([\s\S]+?)\nThe Haxe compiler GPL License/,
  );
  if (terms === null) throw new Error('The Haxe license file has a new form');
  const { version } = json(join(repository, '.haxerc'));
  return {
    title: `Haxe standard library ${version} (MIT)`,
    terms: terms[1].trim(),
  };
}

const notices = new Map();
const add = ({ title, terms }) => notices.set(title, terms);

function addHaxeSources(module) {
  const map = join(
    here,
    module.replace(/(^|\/)dist\//, '$1src-gen/').replace(/\.js$/, '.ts.map'),
  );
  for (const source of json(map).sources) {
    const path = source.replace(/^haxe:\/\/classpath\//, '');
    // Files of this repository have a path from the map. Others have a name.
    if (ownSources.some((folder) => existsSync(join(folder, path)))) continue;
    if (
      path === source &&
      ownSources.some((folder) =>
        resolve(dirname(map), source).startsWith(folder + sep),
      )
    )
      continue;
    // A library can replace a file of the standard library. Name both then.
    const holders = haxeLibraries.filter((folder) =>
      existsSync(join(folder, path)),
    );
    for (const folder of holders)
      add(describe(packageFolder(folder, 'haxelib.json'), 'haxelib.json'));
    // `js/_std` has the JavaScript versions of the standard modules.
    if (
      ['', 'js/_std'].some((folder) =>
        existsSync(join(standardLibrary, folder, path)),
      )
    )
      add(describeStandardLibrary());
    else if (holders.length === 0)
      throw new Error(`No library is known for ${source} in ${module}`);
  }
}

for (const [module, { bytesInOutput }] of Object.entries(
  metafile.outputs[program].inputs,
)) {
  if (bytesInOutput === 0) continue;
  if (module.includes('node_modules/'))
    add(
      describe(
        packageFolder(dirname(resolve(here, module)), 'package.json'),
        'package.json',
      ),
    );
  else addHaxeSources(module);
}

const line = '='.repeat(72);
writeFileSync(
  join(here, 'dist/bin/THIRD_PARTY_NOTICES.txt'),
  [
    `${basename(program)} contains code from these libraries. The build writes this file.`,
    'GameCarry itself has the license GPL-3.0.',
    ...[...notices]
      .sort(([left], [right]) => (left < right ? -1 : 1))
      .map(([title, terms]) => `${line}\n${title}\n${line}\n\n${terms}`),
  ].join('\n\n') + '\n',
);

// The launchers get their line ends here, and not from the Git settings of the
// computer: the Windows command prompt needs CRLF, and a shell needs LF. A file
// copy on Windows has no executable mode, so `chmod` does nothing there.
for (const [name, lineEnd] of [
  ['gamecarry', '\n'],
  ['gamecarry.cmd', '\r\n'],
]) {
  const target = join(here, 'dist/bin', name);
  writeFileSync(
    target,
    text(join(here, 'launcher', name)).replaceAll('\n', lineEnd),
  );
  chmodSync(target, 0o755);
}
