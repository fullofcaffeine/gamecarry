# Haxe-authored static React landing

This package is GameCarry's public, no-account landing page. It is deliberately
separate from `@gamecarry/web-react-proof`, which is the operational desktop
application shell.

The build proves this path:

```text
Haxe LandingPage + DownloadPage + typed route table
  → Genes emits strict TSX
  → generated Node entry asks React to render HTML
  → Vite bundles / and /download into one static release
  → browser hydrates only the homepage #platform-island
```

## Why pre-render instead of an always-on server?

The initial page has no signed-in account data. Its headings, product
explanation, links, and initial platform guidance can be known at build time.
Pre-rendering gives search engines, accessibility tools, CDNs, and people with
JavaScript disabled a complete useful page without paying for a server on every
request.

This is **static pre-rendering**, not a claim that GameCarry will never need a
server. A later signed-in web companion can use a small web service for profile,
billing, and cloud-archive facts. That product is tracked separately; it must
not turn this public page into the desktop workspace running in a browser.

## Why is there a server build at all?

React's `renderToString` runs in Node, so Genes emits a second TSX entry for the
build machine. Vite turns it into `dist-server/prerender.js`, and the package
runs that generated entry once to create `.site/index.html`,
`.site/download/index.html`, and a Haxe-owned route plan.

The host layer is intentionally thin:

- `PrerenderMain.hx` owns the React render and document contents;
- the exact `NodeFs` extern writes the complete private route candidates;
- Vite uses explicit HTML inputs for both routes and bundles the one homepage
  browser entry;
- there is no handwritten JavaScript renderer or duplicated product template.

Both the server and browser entries consume the same Haxe component functions.
`src-gen/`, `.site/`, `dist-server/`, and `dist/` are evidence only.

## Why only one hydrated island?

Most of the page is explanation, so downloading React state for the whole tree
would add work without user value. The server emits the initial Desktop/Mobile
chooser markup. `ClientMain.hx` finds only `#platform-island` and calls
`hydrateRoot` there. Selecting Mobile updates that island; headings and archive
content remain ordinary static HTML.

The browser test disables JavaScript completely and still requires the primary
heading, archive-chain explanation, verification language, and initial chooser
state. A second test enables JavaScript and proves the island hydrates without a
React mismatch.

The download page has no browser entry at all. Its current job is to report
release availability honestly, explain the planned surfaces, and state the
evidence required before a real download link appears.

## Tailwind and the release manifest

The package uses Tailwind's Vite plugin for the new download composition. Its
source directive scans the authored Haxe files directly, so utility names stay
visible before Genes emission. The established homepage CSS remains in place; it
is not being rewritten merely to adopt a build tool.

After Vite emits both pages, a thin Node host reads the Haxe-owned route plan
and writes `dist/release-manifest.json`. The manifest gives both routes one
deployable identity and records every emitted file's byte count and SHA-256
digest. It is release-artifact evidence, not proof that the files were deployed
or that a public binary exists.

## Shared design, separate composition

`@gamecarry/design-tokens` is the small second-consumer extraction from the UI
foundation. The landing and app shell share semantic chalk, graphite, green,
amber, focus, line, and radius values. They do not share page composition:

- the app shell has persistent operational navigation and live archive state;
- the landing page has a public chain-of-custody explanation and no privileged
  filesystem behavior;
- future Expo screens may map the same semantic values into native theme objects
  rather than importing CSS.

No shadcn or application-shell component was extracted just to make the two
pages look related.

## Source maps

Genes emits Haxe → TSX maps whose sources point to logical `src/**/*.hx` paths.
Vite emits the browser TSX → JavaScript map. Genes v1 does not promise automatic
composition of those two map layers, so the output check verifies both honest
boundaries and rejects machine-local, `.site`, or server-build paths.

## Run it

From the repository root:

```bash
pnpm --filter @gamecarry/web-landing build
pnpm --filter @gamecarry/web-landing test
pnpm --filter @gamecarry/web-landing exec vite preview
```

The production artifact is ordinary static HTML, CSS, JavaScript, and maps in
`dist/`. It needs no GameCarry server to be served.
