import assert from 'node:assert/strict';
import { readdir, readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../src-gen/', import.meta.url));

async function sourceFiles(directory) {
  const entries = await readdir(directory, { withFileTypes: true });
  const files = [];
  for (const entry of entries) {
    const absolute = path.join(directory, entry.name);
    if (entry.isDirectory()) files.push(...(await sourceFiles(absolute)));
    else if (entry.isFile() && entry.name.endsWith('.tsx'))
      files.push(absolute);
  }
  return files;
}

const files = await sourceFiles(root);
assert(files.length > 0, 'Expected Genes to emit TSX files.');
const componentPath = path.join(
  root,
  'gamecarry',
  'reactproof',
  'WorldArchive.tsx',
);
const generated = await readFile(componentPath, 'utf8');
const entry = await readFile(
  path.join(root, 'gamecarry', 'reactproof', 'Main.tsx'),
  'utf8',
);

assert.match(
  generated,
  /from ["']@radix-ui\/react-slot["']/,
  'Expected a direct Radix Slot import in generated TSX.',
);
assert.match(
  generated,
  /from ["']react["']/,
  'Expected the generated component to use React directly.',
);
assert.match(
  generated,
  /<Slot[^>]*>[\s\S]*<button/,
  'Expected idiomatic TSX with the imported Slot wrapping one button.',
);
assert.match(
  generated,
  /useState\(1\)/,
  'Expected the semantic Haxe state hook to lower to native React useState.',
);
assert.match(
  generated,
  /eyebrow\?: string \| undefined/,
  'Expected the omitted optional prop to remain optional in TypeScript.',
);
assert.match(
  generated,
  /syncNote: string \| null/,
  'Expected the explicit nullable prop to retain null in TypeScript.',
);
assert.match(
  generated,
  /<main className="workspace" id="workspace">/,
  'Expected a semantic application workspace in generated TSX.',
);
assert.match(
  generated,
  /<nav className="mobile-nav" aria-label="Mobile primary navigation">/,
  'Expected the explicit mobile navigation composition to survive generation.',
);
assert.match(
  generated,
  /<strong id="verification-status" role="status">/,
  'Expected one authoritative live verification status in generated TSX.',
);
assert.doesNotMatch(
  generated,
  /className="verification-result" aria-live=/,
  'The status role must not be nested inside a second live region.',
);
assert.match(
  entry,
  /<Archive bundleName="Minecraft Bedrock" worldCount=\{3\} syncNote=\{null\} \/>/,
  'Expected the caller to pass null while omitting the optional eyebrow prop.',
);
assert.doesNotMatch(
  generated,
  /\bany\b|React\.createElement/,
  'The proof must not weaken types or fall back to createElement wrappers.',
);

process.stdout.write('Verified strict generated React TSX contract.\n');
