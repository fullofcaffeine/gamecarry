# Web landing instructions

The repository root `AGENTS.md` applies in full. This package is the public,
no-account GameCarry landing page.

- Keep product content and React composition in Haxe under `src/`. Generated
  `src-gen/`, `.site/`, and build output are evidence, never editing surfaces.
- Preserve the static-first contract: meaningful headings, product claims, and
  navigation must exist before browser JavaScript runs.
- Hydrate only a named interactive island. Do not turn the landing page into a
  second application shell or hydrate the entire document for convenience.
- Share semantic design tokens and status language with the application shell,
  but do not import its desktop navigation, archive state, or privileged host
  behavior.
- Keep any Node or Vite host layer thin. Haxe/React owns rendered product
  content; host tooling only bundles, runs the generated pre-render entry, and
  writes the complete static artifact.
- Browser changes require strict generated TypeScript, no-JavaScript HTML
  coverage, hydration behavior, narrow-screen containment, accessible focus,
  and reduced-motion evidence.
