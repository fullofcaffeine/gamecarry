import assert from 'node:assert/strict';
import { readdir, readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const read = (relative) => readFile(path.join(root, relative), 'utf8');

const chooser = await read(
  'src-gen/client/gamecarry/landing/PlatformChooser.tsx',
);
const client = await read('src-gen/client/gamecarry/landing/ClientMain.tsx');
const page = await read('src-gen/server/gamecarry/landing/LandingPage.tsx');
const prerender = await read(
  'src-gen/server/gamecarry/landing/PrerenderMain.tsx',
);
const candidateHtml = await read('.site/index.html');
const publicHtml = await read('dist/index.html');

assert.match(
  prerender,
  /from ["']react-dom\/server["']/,
  'The generated server entry must import React server rendering directly.',
);
assert.match(
  prerender,
  /renderToString\(<Page \/>\)/,
  'The generated server entry must render the Haxe-authored page component.',
);
assert.match(
  client,
  /hydrateRoot\(container, <Chooser \/>\)/,
  'The browser entry must hydrate the named island instead of mounting the page.',
);
assert.doesNotMatch(
  client,
  /createRoot|LandingPage/,
  'The browser entry must not replace or hydrate the complete landing page.',
);
assert.match(
  chooser,
  /useState\("Desktop"\)/,
  'The platform chooser must remain native React state in generated TSX.',
);
assert.match(
  page,
  /<main id="main-content">/,
  'The Haxe-authored page must retain semantic product content.',
);
assert.match(
  page,
  /<div id="platform-island"><Chooser \/><\/div>/,
  'The server page must mark the exact subtree that the browser hydrates.',
);

for (const [label, html] of [
  ['private candidate', candidateHtml],
  ['public build', publicHtml],
]) {
  assert.match(
    html,
    /<h1 id="hero-title">Carry the world\.<br\/><em>Keep the proof\.<\/em><\/h1>/,
    `${label} must contain a useful product heading before JavaScript runs.`,
  );
  assert.match(
    html,
    /A handoff you can actually explain\./,
    `${label} must contain the static archive-chain explanation.`,
  );
  assert.match(
    html,
    /id="platform-island"[\s\S]*aria-pressed="true"/,
    `${label} must include the initial island markup, not an empty mount point.`,
  );
}

assert.doesNotMatch(
  `${chooser}\n${client}\n${page}\n${prerender}`,
  /\bany\b|React\.createElement/,
  'The proof must not weaken types or fall back to createElement wrappers.',
);

const haxeMaps = [
  'src-gen/client/gamecarry/landing/ClientMain.tsx.map',
  'src-gen/client/gamecarry/landing/PlatformChooser.tsx.map',
  'src-gen/server/gamecarry/landing/LandingPage.tsx.map',
  'src-gen/server/gamecarry/landing/PrerenderMain.tsx.map',
];

for (const relative of haxeMaps) {
  const map = JSON.parse(await read(relative));
  assert.equal(map.version, 3, `${relative} must be a v3 source map.`);
  assert(
    map.sources.some(
      (source) =>
        source.endsWith('ClientMain.hx') ||
        source.endsWith('PlatformChooser.hx') ||
        source.endsWith('LandingPage.hx') ||
        source.endsWith('PrerenderMain.hx'),
    ),
    `${relative} must point to authored Haxe.`,
  );
  assert(
    map.sources.every(
      (source) =>
        !source.includes('/Users/') &&
        !source.includes('.site/') &&
        !source.includes('dist-server/'),
    ),
    `${relative} must not expose machine-local or candidate paths.`,
  );
}

const serverMap = JSON.parse(await read('dist-server/prerender.js.map'));
assert.equal(serverMap.version, 3, 'The server bundle must have a v3 map.');
assert(
  serverMap.sources.some((source) => source.endsWith('PrerenderMain.tsx')),
  'The server bundle must retain its generated pre-render TSX boundary.',
);
assert(
  serverMap.sources.every(
    (source) =>
      !source.includes('/Users/') &&
      !source.includes('.site/') &&
      !source.includes('dist-server/'),
  ),
  'The server map must not expose machine-local or private build paths.',
);

const browserMaps = (await readdir(path.join(root, 'dist/assets'))).filter(
  (name) => name.endsWith('.js.map'),
);
assert.equal(
  browserMaps.length,
  1,
  'Expected one browser JavaScript source map.',
);
const browserMap = JSON.parse(await read(`dist/assets/${browserMaps[0]}`));
assert(
  browserMap.sources.some((source) => source.endsWith('PlatformChooser.tsx')),
  'The browser bundle must retain its generated TSX source boundary.',
);
assert(
  browserMap.sources.every(
    (source) =>
      !source.includes('/Users/') &&
      !source.includes('.site/') &&
      !source.includes('dist-server/'),
  ),
  'The browser map must not expose machine-local or private build paths.',
);

process.stdout.write(
  'Verified static Haxe React output, one island, strict TSX, and logical maps.\n',
);
