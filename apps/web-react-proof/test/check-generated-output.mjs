import assert from 'node:assert/strict';
import { readdir, readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../src-gen/', import.meta.url));
const sourceRoot = fileURLToPath(new URL('../src/', import.meta.url));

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
const authoredComponent = await readFile(
  path.join(sourceRoot, 'gamecarry', 'reactproof', 'WorldArchive.hx'),
  'utf8',
);
const authoredEntry = await readFile(
  path.join(sourceRoot, 'gamecarry', 'reactproof', 'Main.hx'),
  'utf8',
);
const buildProfile = await readFile(
  fileURLToPath(new URL('../build.hxml', import.meta.url)),
  'utf8',
);

assert.match(
  authoredComponent,
  /@:genes\.reactComponent\s+function WorldArchive\(/,
  'Expected the product source to use the canonical named module component.',
);
assert.doesNotMatch(
  authoredComponent,
  /@:jsx_inline_markup|@:genes\.moduleFunction|class WorldArchive|function Component\(/,
  'The component must not restore redundant markup/module annotations or the old holder class.',
);
assert.match(
  authoredEntry,
  /import gamecarry\.reactproof\.WorldArchive\.WorldArchive;/,
  'Expected Main to import the exact same-name module function.',
);
assert.doesNotMatch(
  authoredEntry,
  /@:jsx_inline_markup|\.Component|final Archive/,
  'Main must rely on the TSX build profile and render the exact component directly.',
);
assert.doesNotMatch(
  buildProfile,
  /genes\.react\.inline_markup/,
  'The genes.ts profile already enables HXX parsing and must not repeat the classic-profile define.',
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
  /export function WorldArchive\(/,
  'Expected the Haxe module function to become a direct named React export.',
);
assert.doesNotMatch(
  generated,
  /export class WorldArchive|WorldArchive\.Component|Register\.setHxClass/,
  'A module component must not recreate the removed holder class or its static bridge.',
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
  /import \{WorldArchive\} from ["']\.\/WorldArchive["']/,
  'Expected one direct ESM import for the named component.',
);
assert.match(
  entry,
  /<WorldArchive bundleName="Minecraft Bedrock" worldCount=\{3\} syncNote=\{null\} \/>/,
  'Expected the caller to render the exact named component while omitting the optional eyebrow prop.',
);
assert.doesNotMatch(
  entry,
  /\bArchive\b|\.Component/,
  'The call site must not recreate the old component alias or static-field API.',
);
assert.doesNotMatch(
  generated,
  /\bany\b|React\.createElement/,
  'The proof must not weaken types or fall back to createElement wrappers.',
);

process.stdout.write('Verified strict generated React TSX contract.\n');
