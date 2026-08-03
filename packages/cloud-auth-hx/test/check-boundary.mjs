import assert from 'node:assert/strict';
import { readdir, readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const packageRoot = fileURLToPath(new URL('../', import.meta.url));

async function filesUnder(relativeDirectory, extension) {
  const absoluteDirectory = path.join(packageRoot, relativeDirectory);
  const entries = await readdir(absoluteDirectory, { withFileTypes: true });
  const files = [];

  for (const entry of entries) {
    const relative = path.join(relativeDirectory, entry.name);
    if (entry.isDirectory())
      files.push(...(await filesUnder(relative, extension)));
    else if (entry.isFile() && entry.name.endsWith(extension))
      files.push(relative);
  }

  return files;
}

const haxeFiles = await filesUnder('src', '.hx');
const generatedFiles = await filesUnder('src-gen/gamecarry/auth', '.ts');
const declarationFiles = await filesUnder('dist/gamecarry/auth', '.d.ts');
const forbiddenHaxe = [
  /\bDynamic\b/,
  /\bAny\b/,
  /\buntyped\b/,
  /\bReflect\b/,
  /\b(?:hono|trpc|better_auth|js\.html|tink\.web)\b/,
];

for (const relative of haxeFiles) {
  const source = await readFile(path.join(packageRoot, relative), 'utf8');
  for (const forbidden of forbiddenHaxe) {
    assert.doesNotMatch(
      source,
      forbidden,
      `${relative} introduced a broad type or host/provider import: ${forbidden}`,
    );
  }
}

for (const relative of generatedFiles) {
  const source = await readFile(path.join(packageRoot, relative), 'utf8');
  assert.doesNotMatch(
    source,
    /\bany\b/,
    `${relative} widened the public generated TypeScript to any.`,
  );
}

for (const relative of declarationFiles) {
  const source = await readFile(path.join(packageRoot, relative), 'utf8');
  assert.doesNotMatch(
    source,
    /\bany\b/,
    `${relative} widened the public declaration surface to any.`,
  );
}

console.log(
  `Verified ${haxeFiles.length} portable Haxe sources, ${generatedFiles.length} generated TypeScript files, and ${declarationFiles.length} declarations stay inside the cafauth PR0 boundary.`,
);
