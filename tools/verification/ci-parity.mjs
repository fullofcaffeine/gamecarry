/**
 * Reads the current compatibility scripts and returns their semantic lane
 * selections in execution order. CML owns the lane meaning. This parser only
 * proves that the temporary package-script entrypoint still invokes the same
 * selections until an action-backed Caf runner replaces it.
 */
export function verificationSelectionsFromPackageScripts(packageJson) {
  const scripts = requireScripts(packageJson);
  const verify = splitChain(requireScript(scripts, 'ci:verify'), 'ci:verify');
  const selections = [];

  for (const segment of verify) {
    const rootScript = parseRootScript(segment, 'ci:verify');
    if (rootScript === 'test') {
      selections.push(...testSelections(scripts));
    } else {
      requireScript(scripts, rootScript);
      selections.push(`pnpm:root:${rootScript}`);
    }
  }
  return selections;
}

function testSelections(scripts) {
  const segments = splitChain(requireScript(scripts, 'test'), 'test');
  return segments.map((segment) => {
    const filtered = /^pnpm --filter ([^\s]+) ([a-z0-9:-]+)$/u.exec(segment);
    if (filtered !== null) {
      return `pnpm:${filtered[1]}:${filtered[2]}`;
    }
    const rootScript = parseRootScript(segment, 'test');
    requireScript(scripts, rootScript);
    return `pnpm:root:${rootScript}`;
  });
}

function requireScripts(packageJson) {
  if (
    packageJson === null ||
    typeof packageJson !== 'object' ||
    packageJson.scripts === null ||
    typeof packageJson.scripts !== 'object' ||
    Array.isArray(packageJson.scripts)
  ) {
    throw new Error('GameCarry package.json must contain a scripts object.');
  }
  return packageJson.scripts;
}

function requireScript(scripts, name) {
  const value = scripts[name];
  if (typeof value !== 'string' || value.trim().length === 0) {
    throw new Error(`GameCarry package script is missing: ${name}.`);
  }
  return value;
}

function splitChain(script, name) {
  const parts = script.split('&&').map((part) => part.trim());
  if (parts.length === 0 || parts.some((part) => part.length === 0)) {
    throw new Error(
      `GameCarry package script has an unsupported chain: ${name}.`,
    );
  }
  return parts;
}

function parseRootScript(segment, owner) {
  const match = /^pnpm ([a-z0-9:-]+)$/u.exec(segment);
  if (match === null) {
    throw new Error(
      `GameCarry package script has an unsupported command in ${owner}: ${segment}.`,
    );
  }
  return match[1];
}
