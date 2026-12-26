import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readdir, readFile, stat } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const read = (relative) => readFile(path.join(root, relative), 'utf8');

const chooser = await read(
  'src-gen/client/gamecarry/landing/PlatformChooser.tsx',
);
const client = await read('src-gen/client/gamecarry/landing/ClientMain.tsx');
const page = await read('src-gen/server/gamecarry/landing/LandingPage.tsx');
const downloadPage = await read(
  'src-gen/server/gamecarry/landing/DownloadPage.tsx',
);
const routes = await read('src-gen/server/gamecarry/landing/LandingRoutes.tsx');
const prerender = await read(
  'src-gen/server/gamecarry/landing/PrerenderMain.tsx',
);
const candidateHtml = await read('.site/index.html');
const candidateDownloadHtml = await read('.site/download/index.html');
const publicHtml = await read('dist/index.html');
const publicDownloadHtml = await read('dist/download/index.html');
const routePlan = JSON.parse(await read('.site/release-route-plan.json'));
const releaseManifest = JSON.parse(await read('dist/release-manifest.json'));

assert.match(
  prerender,
  /from ["']react-dom\/server["']/,
  'The generated server entry must import React server rendering directly.',
);
assert.match(
  prerender,
  /renderToString\(route\.render\(\)\)/,
  'The generated server entry must render each Haxe-authored route component.',
);
assert.match(
  prerender,
  /gamecarry\.landing-route-plan@1/,
  'The Haxe host must emit the route authority consumed by the release manifest.',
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
  /const \[platformState, setPlatformState\] = useState<string>\("Desktop"\);/,
  'The platform chooser must remain one native, typed React state pair in generated TSX.',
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
assert.match(
  downloadPage,
  /<h1 id="download-title"/,
  'The download page must remain authored as strict generated TSX.',
);
assert.match(
  routes,
  /"\/download"/,
  'The typed Haxe route table must own the download path.',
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

for (const [label, html] of [
  ['private download candidate', candidateDownloadHtml],
  ['public download build', publicDownloadHtml],
]) {
  assert.match(
    html,
    /<h1 id="download-title"[^>]*>Downloads that arrive with <em[^>]*>their receipts\.<\/em><\/h1>/,
    `${label} must contain useful release-status content before JavaScript runs.`,
  );
  assert.match(
    html,
    /Public installers are not available yet/,
    `${label} must state current availability truthfully.`,
  );
  assert.doesNotMatch(
    html,
    /<script\b|href="[^"]+\.(?:dmg|exe|msi|pkg|zip|tar|deb|rpm|AppImage)"/,
    `${label} must not hydrate or publish an unverified binary link.`,
  );
}

assert.deepEqual(routePlan, {
  schemaVersion: 'gamecarry.landing-route-plan@1',
  deployable: 'gamecarry:deployable:web-landing',
  routes: [
    { path: '/', document: 'index.html', browserEntry: true },
    {
      path: '/download',
      document: 'download/index.html',
      browserEntry: false,
    },
  ],
});
assert.deepEqual(releaseManifest.routes, routePlan.routes);
assert.equal(releaseManifest.deployable, 'gamecarry:deployable:web-landing');
assert.equal(
  releaseManifest.schemaVersion,
  'gamecarry.static-release-manifest@1',
);

for (const file of releaseManifest.files) {
  const contents = await readFile(path.join(root, 'dist', file.path));
  const metadata = await stat(path.join(root, 'dist', file.path));
  assert.equal(
    file.bytes,
    metadata.size,
    `${file.path} byte count must match.`,
  );
  assert.equal(
    file.sha256,
    createHash('sha256').update(contents).digest('hex'),
    `${file.path} digest must match.`,
  );
}

const releasePaths = releaseManifest.files.map((file) => file.path);
assert.deepEqual(
  [...releasePaths].sort(),
  releasePaths,
  'Release files must be recorded in deterministic path order.',
);
assert(releasePaths.includes('index.html'));
assert(releasePaths.includes('download/index.html'));
const tailwindCss = releasePaths.find(
  (relative) => relative.startsWith('assets/') && relative.endsWith('.css'),
);
assert(tailwindCss, 'The static release must contain its Tailwind CSS asset.');
assert.match(
  await read(`dist/${tailwindCss}`),
  /\.rotate-\\\[1deg\\\]/,
  'Tailwind must compile the Haxe-authored utility classes.',
);

assert.doesNotMatch(
  `${chooser}\n${client}\n${page}\n${downloadPage}\n${routes}\n${prerender}`,
  /\bany\b|React\.createElement/,
  'The proof must not weaken types or fall back to createElement wrappers.',
);

const haxeMaps = [
  'src-gen/client/gamecarry/landing/ClientMain.tsx.map',
  'src-gen/client/gamecarry/landing/PlatformChooser.tsx.map',
  'src-gen/server/gamecarry/landing/LandingPage.tsx.map',
  'src-gen/server/gamecarry/landing/DownloadPage.tsx.map',
  'src-gen/server/gamecarry/landing/LandingRoutes.tsx.map',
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
        source.endsWith('DownloadPage.hx') ||
        source.endsWith('LandingRoutes.hx') ||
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
