# GameCarry documentation

- [Application UI foundation](design/GAMECARRY_UI_FOUNDATION.md)
- [Architecture decision records](decisions/README.md) — durable choices and
  their tradeoffs.
- [Package and authority ownership](architecture/PACKAGE_OWNERSHIP.md) — where
  semantics, platform facts, effects, and compiler work belong.
- [Threat model](threat-model/THREAT_MODEL.md) — assets, boundaries, required
  controls, truthful outcome states, and validation evidence.
- [Clean-build and CI contract](CI.md) — deterministic local/hosted gates.
- [Test pyramid and platform conformance](quality/TEST_PYRAMID.md) — proof
  layers, synthetic fixtures, platform lanes, and required Bead gates.
- [Minecraft Bedrock capability matrix](minecraft/BEDROCK_CAPABILITY_MATRIX.md)
  — source-backed discovery, backup, restore, import-handoff, version, and
  platform limitations for the first-party plugin.
- [Haxe-authored React application shell](../apps/web-react-proof/README.md) —
  the responsive desktop/mobile reference composition from checked Haxe through
  strict Genes TSX to real Chromium interactions.
- [Static Haxe-authored React landing](../apps/web-landing/README.md) — useful
  build-time HTML plus one client-hydrated island, without an always-on server.
- [Beads planning-handle map](beads-handle-map.md) — stable PRD handles mapped
  to generated Beads IDs.

The implementation PRD is the design baseline and Beads is the live task
authority. These documents explain constraints; they do not replace Beads status
or executable acceptance evidence.
