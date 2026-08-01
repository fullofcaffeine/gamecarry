# GameCarry documentation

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
- [Haxe-authored React browser proof](../apps/web-react-proof/README.md) — the
  first visible GameCarry seam from checked Haxe through strict Genes TSX to a
  real Chromium interaction.
- [Haxe-first tRPC/Hono proof](../packages/hxrpc-proof/README.md) — a bounded
  experiment showing where Haxe contracts end and native tRPC composition
  begins, including the one untrusted transport seam and deliberate non-goals.
- [Beads planning-handle map](beads-handle-map.md) — stable PRD handles mapped
  to generated Beads IDs.

The implementation PRD is the design baseline and Beads is the live task
authority. These documents explain constraints; they do not replace Beads status
or executable acceptance evidence.
