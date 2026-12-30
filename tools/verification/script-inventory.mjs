import { glob, readFile } from 'node:fs/promises';
import path from 'node:path';

/**
 * Package scripts without a CML description, each with a reviewed reason.
 *
 * Add a script here only if it starts a described check in another way, or if
 * it only builds, starts, or sets up something for a person. A new simulation,
 * test, or deployment needs a declaration in `caf/` instead. The three checks
 * that have "no lane yet" are older than this rule.
 */
export const reviewedScripts = Object.freeze({
  'pnpm:root:ci:verify:public': 'ci:verify without the private source',
  'pnpm:root:format': 'writes the format that the format:check lane checks',
  'pnpm:root:hooks:install': 'sets up Git hooks for one clone',
  'pnpm:root:hooks:status': 'prints the state of the Git hooks',
  'pnpm:root:postinstall': 'pnpm starts it to download Haxe libraries',
  'pnpm:root:prepare': 'pnpm starts it to set up Git hooks',
  'pnpm:root:test:hooks':
    'the hosted secret-scan job starts it; it has no lane yet',
  'pnpm:root:test:strict-diagnostics':
    'the test:determinism lane starts the same check',
  'pnpm:root:toolchain': 'prints what the toolchain:check lane checks',
  'pnpm:@gamecarry/cli:build:dependencies': 'builds packages with own lanes',
  'pnpm:@gamecarry/desktop:start': 'a person starts the application',
  'pnpm:@gamecarry/gamecarry-ops:build': 'the test lane starts this build',
  'pnpm:@gamecarry/gamecarry-ops:dev': 'a person starts the application',
  'pnpm:@gamecarry/gamecarry-ops-hx:build': 'the same command as the test lane',
  'pnpm:@gamecarry/mobile:android': 'a person starts the application',
  'pnpm:@gamecarry/mobile:build:android': 'only builds; it checks no behavior',
  'pnpm:@gamecarry/mobile:build:dependencies': 'a part of the smoke test lane',
  'pnpm:@gamecarry/mobile:build:ios': 'only builds; it checks no behavior',
  'pnpm:@gamecarry/mobile:ios': 'a person starts the application',
  'pnpm:@gamecarry/mobile:native:generate': 'writes the native project',
  'pnpm:@gamecarry/mobile:start': 'a person starts the application',
  'pnpm:@gamecarry/mobile:typecheck': 'a compiler check; it has no lane yet',
  'pnpm:@gamecarry/storage-dropbox-hx:test:sandbox':
    'needs a real test account of a person; it has no lane yet',
  'pnpm:@gamecarry/web-landing:test:smoke': 'a part of the test lane',
  'pnpm:@gamecarry/web-react-proof:dev': 'a person starts the application',
});

/**
 * Reads the scripts of the root package and of each workspace package. A key
 * has the form of a CML lane selection, such as `pnpm:@gamecarry/cli:test`.
 */
export async function readPackageScripts(root) {
  const scripts = new Map();
  const add = async (file, owner) => {
    const packageJson = JSON.parse(await readFile(file, 'utf8'));
    for (const [name, command] of Object.entries(packageJson.scripts ?? {}))
      scripts.set(`pnpm:${owner ?? packageJson.name}:${name}`, command);
  };
  await add(path.join(root, 'package.json'), 'root');
  // The two patterns of `pnpm-workspace.yaml`. A folder without a manifest is
  // not a package, for example one that Git left behind after a removal.
  for await (const file of glob('{apps,packages}/*/package.json', {
    cwd: root,
  }))
    await add(path.join(root, file));
  return scripts;
}

/** The scripts that one command starts, or `null` for a part that is not pnpm. */
function calledScripts(key, command) {
  const owner = key.slice('pnpm:'.length, key.indexOf(':', 'pnpm:'.length));
  return command.split('&&').map((part) => {
    const call =
      /^pnpm (?:--filter (@gamecarry\/[a-z0-9-]+) )?(?:run )?([a-z0-9:-]+)$/u.exec(
        part.trim(),
      );
    return call && `pnpm:${call[1] ?? owner}:${call[2]}`;
  });
}

/**
 * Lists each script that has no description. A script is described if
 *
 * - a CML lane selects it, or a described script starts it; or
 * - it only starts described scripts, so it is another name for them; or
 * - `reviewed` gives a reason.
 *
 * An entry of `reviewed` that is not necessary is an error too, so the list
 * cannot keep names of scripts that are gone or that a lane now runs.
 */
export function undescribedScripts(scripts, laneSelections, reviewed) {
  const described = new Set();
  const describe = (key) => {
    if (!scripts.has(key) || described.has(key)) return;
    described.add(key);
    for (const called of calledScripts(key, scripts.get(key)))
      if (called) describe(called);
  };
  const describeOtherNames = () => {
    const before = described.size;
    for (const [key, command] of scripts)
      if (calledScripts(key, command).every((called) => described.has(called)))
        describe(key);
    if (described.size > before) describeOtherNames();
  };
  laneSelections.forEach(describe);
  describeOtherNames();
  const unnecessary = Object.keys(reviewed).filter(
    (key) => !scripts.has(key) || described.has(key),
  );
  if (unnecessary.length > 0)
    throw new Error(
      `Reviewed scripts that need no entry: ${unnecessary.join(', ')}.`,
    );
  Object.keys(reviewed).forEach(describe);
  describeOtherNames();
  return [...scripts.keys()].filter((key) => !described.has(key));
}
