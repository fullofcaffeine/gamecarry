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
const generatedDestinations = await readFile(
  path.join(root, 'gamecarry', 'reactproof', 'StorageDestinations.tsx'),
  'utf8',
);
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
const retainedProps = generated.match(
  /const (tmp\d+) = \{"className": "verify-action" as const, "onClick": runVerification\};/,
);
assert.ok(
  retainedProps,
  'Expected the retained imported-Slot schedule to use one ordinary property object.',
);
const retainedPropsName = retainedProps[1];
const retainedSlot = generated.match(
  /const (tmp\d+): JSX\.Element = <Slot className=\{(tmp\d+)\.className\} onClick=\{\2\.onClick\}>/,
);
assert.ok(
  retainedSlot,
  'Expected Slot to remain in one retained element local.',
);
assert.equal(
  retainedSlot[2],
  retainedPropsName,
  'Expected Slot to read both values from the same retained ordinary property object.',
);
const firstSlotChildIndex = generated.indexOf('<span className="button-icon"');
assert.ok(
  generated.indexOf(retainedProps[0]) < firstSlotChildIndex,
  'Imported component properties must still be evaluated before the child elements.',
);
assert.ok(
  firstSlotChildIndex < retainedSlot.index,
  'Child elements must still be evaluated before the imported parent element.',
);
assert.doesNotMatch(
  generated,
  /__genesJsxProp(?:Name|Value|Next)|__genesJsxPropsEnd/,
  'Compiler-only linked HXX property fields must not leak into safe source TSX.',
);
assert.match(
  generated,
  /const \[passState, setPassState\] = useState<number>\(1\);/,
  'Expected the semantic Haxe state hook to lower to one native, typed React useState pair.',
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
  /<section className="destinations-section" id="destinations" aria-labelledby="destinations-title">/,
  'Expected the typed archive-destination section in generated TSX.',
);
assert.match(
  generated,
  /<ul className="destination-ledger" aria-label="Archive storage destinations">/,
  'Expected one named destination list for assistive technology.',
);
assert.match(
  generatedDestinations,
  /state: "is-disconnected" \| "is-planned" \| "is-supported"/,
  'Expected the destination state to remain a closed TypeScript union.',
);
assert.match(
  generatedDestinations,
  /export function defaultStorageDestinations\(\): StorageDestinationsView/,
  'Expected the Haxe factory to become a direct module function.',
);
assert.doesNotMatch(
  generatedDestinations,
  /StorageDestinations_Fields_|Register\.setHxClass/,
  'The display-fact factory must not require a synthetic holder class.',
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
  /<WorldArchive bundleName="Minecraft Bedrock" worldCount=\{3\} syncNote=\{null\} destinations=\{destinations\} \/>/,
  'Expected the caller to render the exact named component while omitting the optional eyebrow prop.',
);
assert.doesNotMatch(
  entry,
  /\bArchive\b|\.Component/,
  'The call site must not recreate the old component alias or static-field API.',
);
assert.doesNotMatch(
  generated + generatedDestinations,
  /\bany\b|React\.createElement/,
  'The proof must not weaken types or fall back to createElement wrappers.',
);

process.stdout.write('Verified strict generated React TSX contract.\n');
