# GameCarry documentation

- [Project status](STATUS.md) — what works today, what is being built, and what
  comes later.
- [Try a backup on a Windows PC](TRY_A_BACKUP.md) — exact commands for a test
  with a copy of a world.
- [Development guide](DEVELOPMENT.md) — tools, setup, checks, maintained
  dependency forks, and a tour of each package.
- [Application UI foundation](design/GAMECARRY_UI_FOUNDATION.md)
- [Architecture decision records](decisions/README.md) — durable choices and
  their tradeoffs.
- [Product-local tRPC proof](decisions/0007-product-local-trpc-proof.md) — how
  Haxe can own cloud procedures while preserving a genuine native tRPC router,
  and the evidence required before any reusable `hxrpc` extraction.
- [Independent tRPC architecture review](reviews/2026-08-01-hxrpc-oracle-review.md)
  — the bounded Oracle verdict, evidence actually executed, and explicit
  non-evidence behind that decision.
- [Package and authority ownership](architecture/PACKAGE_OWNERSHIP.md) — where
  semantics, platform facts, effects, and compiler work belong.
- [Cafops backends and Cafetera extraction](architecture/CAFOPS_BACKENDS_AND_EXTRACTION.md)
  — how Ansible, optional Pulumi, native verification, receipts, and later
  product-neutral extraction fit together.
- [Threat model](threat-model/THREAT_MODEL.md) — assets, boundaries, required
  controls, truthful outcome states, and validation evidence.
- [Canonical tree observations](TREE_OBSERVATIONS.md) — strict portable audit
  records, execution-bound live admission, and deterministic artifact candidates
  for planned plugin enumerations.
- [Process observations](PROCESS_OBSERVATIONS.md) — closed `processAbsent`
  facts, exact receipt admission, normal blocked outcomes, and explicit limits.
- [Clean-build and CI contract](CI.md) — deterministic local/hosted gates.
- [Independent bundle verification](BUNDLE_VERIFICATION.md) — how GameCarry
  streams every closed archive entry and publishes an exact receipt sidecar.
- [Operation progress and terminal evidence](OPERATION_EVENTS.md) — how one Haxe
  contract carries truthful progress across CLI, Electron, and mobile.
- [Test trophy and platform conformance](quality/TEST_PYRAMID.md) — proof
  layers, synthetic fixtures, platform lanes, and required Bead gates.
- [Device journey test](DEVICE_JOURNEY.md) — one world travels between simulated
  devices with a mock game, how to repeat a seed, and what this does not prove.
- [Minecraft Bedrock capability matrix](minecraft/BEDROCK_CAPABILITY_MATRIX.md)
  — source-backed discovery, backup, restore, import-handoff, version, and
  platform limitations for the first-party plugin.
- [Haxe-authored React application shell](../apps/web-react-proof/README.md) —
  the responsive desktop/mobile reference composition from checked Haxe through
  strict Genes TSX to real Chromium interactions.
- [Expo mobile development shell](../apps/mobile/README.md) — the native
  development-build and Haxe-authored mobile handoff boundary.
- [React Native Haxe bindings](../packages/react-native-hx/README.md) — the
  focused native-component, event, accessibility, and style contract.
- [Expo Haxe bindings](../packages/expo-hx/README.md) — the focused typed root
  registration contract and strict Expo declaration boundary.
- [Static Haxe-authored React landing](../apps/web-landing/README.md) — useful
  build-time HTML plus one client-hydrated island, without an always-on server.
- [Beads planning-handle map](beads-handle-map.md) — stable PRD handles mapped
  to generated Beads IDs.
- [Beads context hooks in Codex](BEADS_CODEX_HOOKS.md) — why Codex displays
  lifecycle-hook messages, what Beads contributes, and whether a refresh writes
  task data.

The implementation PRD is the design baseline and Beads is the live task
authority. These documents explain constraints; they do not replace Beads status
or executable acceptance evidence.
