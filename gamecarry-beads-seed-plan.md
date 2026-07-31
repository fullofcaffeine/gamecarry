# GameCarry — Beads Seed Plan

**Status:** implementation-ready seed graph
**Companion:** `gamecarry-implementation-prd.md`
**Planning handles:** the `GC-*` identifiers below are stable document handles, not preassigned Beads IDs.

> Beads is the live task authority after seeding. This document defines the initial graph and acceptance baseline; it is not a second status tracker.

## 1. Seeding rules

1. Initialize Beads only in a genuinely new repository: `bd init --prefix gc`, then `bd setup codex` and `bd prime`.
2. Create `GC-ROOT`, then the epic records, then only the tasks needed for the current milestone. Keep the remaining plan durable here and seed just in time.
3. Put the planning handle at the beginning of each Bead title, for example `[GC-FND.3] Prove Haxe to strict TypeScript in a Node CLI`.
4. Record the generated Beads ID beside the planning handle in a small `docs/beads-handle-map.md`; never depend on guessed IDs.
5. Use parent-child links for hierarchy. Add blocking edges separately in requirement direction: `bd dep add <blocked-child> <blocking-prerequisite>`.
6. Use `--description`, `--design`, and `--acceptance` (or the current equivalent discovered through `bd create --help`) so each task is executable without reopening this entire PRD.
7. Use P0 only for data-loss/corruption, archive escape, secret leakage, capability bypass, unsafe crypto, false restore status, or release containment. Product features remain P1/P2 even when important.
8. Do not use loose `relates-to` edges where a parent, blocker, discovered-from, or human-decision relationship is known.
9. Run `bd dep cycles`, `bd lint`, `bd ready --json`, and `bd blocked` after each seeding batch.
10. Claim one ready task atomically. Discovered work becomes a linked Bead; do not silently enlarge the claimed task.

## 2. Priority and type convention

| Value | Meaning in GameCarry |
|---|---|
| P0 | Release-stopping safety/containment work: data loss, corruption, archive escape, credentials, malicious plugin authority, unreviewed crypto, or false success |
| P1 | Required MVP or milestone capability |
| P2 | Planned post-MVP capability or design decision |
| P3 | Experimental/optional later work |
| `epic` | Outcome/workstream parent; do not use as a substitute for executable child tasks |
| `task` | A reviewable unit with deterministic acceptance evidence |

## 3. Milestone exit graph

```mermaid
flowchart LR
  M0["M0 Foundation"] --> M1["M1 Bundle + restore + Bedrock CLI"]
  M1 --> M2["M2 Projections + Electron"]
  M2 --> M3["M3 Expo mobile assistant / MVP"]
  M3 --> M4["M4 Direct cloud + encryption"]
  M4 --> M5["M5 Plugin workbench + second game"]
  M5 --> M6["M6 Selective whole-game portability"]
```

The dependency DAG below is authoritative at the task level; milestone arrows are only a compressed view.

## 4. Root and epic records

### `GC-ROOT` — GameCarry product

- **Type / priority:** `epic` / P1
- **Milestone:** Program
- **Purpose:** Deliver a local-first, verifiable game backup and portability product, beginning with Minecraft Bedrock.
- **Acceptance:**
  - All MVP release gates are closed with evidence.
  - No open P0 data-loss, archive-safety, credential, or plugin-containment issue remains.
  - The Windows-to-mobile Minecraft flow is demonstrated on real devices.

### `GC-FND` — Foundation, contracts, and downstream Genes acceptance

- **Type / priority:** `epic` / P1
- **Milestone:** M0
- **Parent:** `GC-ROOT`
- **Purpose:** Own the foundation, contracts, and downstream genes acceptance workstream.
- **Acceptance:**
  - All child Beads required by the mapped milestone are closed.
  - Exit evidence is linked from the epic before closure.

### `GC-PLG` — Safe plugin substrate

- **Type / priority:** `epic` / P1
- **Milestone:** M0–M5
- **Parent:** `GC-ROOT`
- **Purpose:** Own the safe plugin substrate workstream.
- **Acceptance:**
  - All child Beads required by the mapped milestone are closed.
  - Exit evidence is linked from the epic before closure.

### `GC-BND` — Verified bundle engine

- **Type / priority:** `epic` / P1
- **Milestone:** M1
- **Parent:** `GC-ROOT`
- **Purpose:** Own the verified bundle engine workstream.
- **Acceptance:**
  - All child Beads required by the mapped milestone are closed.
  - Exit evidence is linked from the epic before closure.

### `GC-RST` — Transactional restore engine

- **Type / priority:** `epic` / P1
- **Milestone:** M1
- **Parent:** `GC-ROOT`
- **Purpose:** Own the transactional restore engine workstream.
- **Acceptance:**
  - All child Beads required by the mapped milestone are closed.
  - Exit evidence is linked from the epic before closure.

### `GC-MC` — Minecraft Bedrock first-party plugin

- **Type / priority:** `epic` / P1
- **Milestone:** M1–M3
- **Parent:** `GC-ROOT`
- **Purpose:** Own the minecraft bedrock first-party plugin workstream.
- **Acceptance:**
  - All child Beads required by the mapped milestone are closed.
  - Exit evidence is linked from the epic before closure.

### `GC-STO` — Storage, cloud, and encryption

- **Type / priority:** `epic` / P1
- **Milestone:** M0–M4
- **Parent:** `GC-ROOT`
- **Purpose:** Own the storage, cloud, and encryption workstream.
- **Acceptance:**
  - All child Beads required by the mapped milestone are closed.
  - Exit evidence is linked from the epic before closure.

### `GC-DESK` — CLI and Electron desktop

- **Type / priority:** `epic` / P1
- **Milestone:** M1–M2
- **Parent:** `GC-ROOT`
- **Purpose:** Own the cli and electron desktop workstream.
- **Acceptance:**
  - All child Beads required by the mapped milestone are closed.
  - Exit evidence is linked from the epic before closure.

### `GC-MOB` — Expo mobile import assistant

- **Type / priority:** `epic` / P1
- **Milestone:** M3
- **Parent:** `GC-ROOT`
- **Purpose:** Own the expo mobile import assistant workstream.
- **Acceptance:**
  - All child Beads required by the mapped milestone are closed.
  - Exit evidence is linked from the epic before closure.

### `GC-QA` — Quality, security, and release

- **Type / priority:** `epic` / P1
- **Milestone:** M0–M5
- **Parent:** `GC-ROOT`
- **Purpose:** Own the quality, security, and release workstream.
- **Acceptance:**
  - All child Beads required by the mapped milestone are closed.
  - Exit evidence is linked from the epic before closure.

### `GC-INST` — Install recipes and selective whole-game portability

- **Type / priority:** `epic` / P2
- **Milestone:** M6
- **Parent:** `GC-ROOT`
- **Purpose:** Own the install recipes and selective whole-game portability workstream.
- **Acceptance:**
  - All child Beads required by the mapped milestone are closed.
  - Exit evidence is linked from the epic before closure.

## 5. Executable task graph

## 5.1 Foundation, contracts, and downstream Genes acceptance

### `GC-FND.1` — Bootstrap the downstream monorepo and Beads safely

- **Type / priority:** `task` / P1
- **Milestone:** M0
- **Parent:** `GC-FND`
- **Blocked by:** none
- **Purpose:** Create the new GameCarry repository without putting product code in Genes.
- **Acceptance:**
  - Repository has pnpm workspaces, Lix/Haxe configuration, formatting, ignore rules, and an MIT/other owner-selected license placeholder.
  - `bd init --prefix gc`, `bd setup codex`, `bd prime`, and `bd ready --json` work.
  - No existing Beads database is reinitialized or overwritten.
  - A README points to the PRD and records that Beads is live task authority.

### `GC-FND.2` — Pin and record the Genes consumer toolchain

- **Type / priority:** `task` / P1
- **Milestone:** M0
- **Parent:** `GC-FND`
- **Blocked by:** `GC-FND.1`
- **Purpose:** Make the compiler and JS/Haxe toolchain reproducible.
- **Acceptance:**
  - Genes is pinned by immutable release/commit rather than an unbounded branch.
  - Node, pnpm, Haxe, Lix, TypeScript, and Java versions needed by the build are pinned or checked.
  - A provenance command prints exact versions in CI and local doctor output.
  - The project does not copy compiler internals into the product repo.

### `GC-FND.3` — Prove Haxe to strict TypeScript in a Node CLI

- **Type / priority:** `task` / P1
- **Milestone:** M0
- **Parent:** `GC-FND`
- **Blocked by:** `GC-FND.2`
- **Purpose:** Establish the smallest real downstream acceptance fixture for Genes.
- **Acceptance:**
  - A Haxe `Main` compiles through Genes to split ESM TypeScript.
  - Generated output passes strict `tsc` with no broad `any` escape.
  - A Node runtime test executes the generated command.
  - Generated output is deterministic across two clean builds.
  - Any compiler-owned failure is reduced and filed in the Genes repository rather than patched product-locally.

### `GC-FND.4` — Prove Haxe-authored React DOM through Genes

- **Type / priority:** `task` / P1
- **Milestone:** M0
- **Parent:** `GC-FND`
- **Blocked by:** `GC-FND.3`
- **Purpose:** Exercise Genes React/HXX against the desktop web renderer before building the shell.
- **Acceptance:**
  - A small Haxe component emits valid strict TSX and renders in a browser test.
  - Props, events, hooks, null/undefined boundaries, and an imported npm component are type-checked.
  - The same fixture has a focused generated-output assertion.
  - No Electron privilege is required by the fixture.

### `GC-FND.5` — Define executable core contracts and codecs

- **Type / priority:** `task` / P1
- **Milestone:** M0
- **Parent:** `GC-FND`
- **Blocked by:** `GC-FND.3`
- **Purpose:** Create the typed thin waist used by every shell and plugin.
- **Acceptance:**
  - Versioned types exist for Artifact, Installation, CapabilityReport, BackupPlan, RestorePlan, OperationReceipt, BundleManifest, and PluginManifest.
  - JSON codecs fail closed on unknown major versions and malformed fields.
  - Golden fixtures cover valid, invalid, forward-minor, and unknown-major cases.
  - The contracts contain no Electron, Expo, Minecraft path, or cloud-provider implementation detail.

### `GC-FND.6` — Establish deterministic CI and clean-build gates

- **Type / priority:** `task` / P1
- **Milestone:** M0
- **Parent:** `GC-FND`
- **Blocked by:** `GC-FND.3`, `GC-FND.5`
- **Purpose:** Make correctness reproducible before product features accumulate.
- **Acceptance:**
  - CI runs Haxe compile, strict `tsc`, unit tests, schema fixtures, generated-output determinism, secret scanning, and dependency audit.
  - A clean checkout can build without untracked generated prerequisites.
  - CI fails when generated output or lock state is stale.
  - Commands are documented and identical locally and in CI where practical.

### `GC-FND.7` — Record architecture, authority, and threat-model ADRs

- **Type / priority:** `task` / P1
- **Milestone:** M0
- **Parent:** `GC-FND`
- **Blocked by:** `GC-FND.1`
- **Purpose:** Prevent later agents from collapsing security and package boundaries.
- **Acceptance:**
  - ADRs record Electron+Expo, CLI-first, downstream Genes ownership, raw-plus-projection bundles, declarative plugins, and mobile handoff semantics.
  - Threat model names archive traversal, symlinks, decompression bombs, race conditions, partial writes, credentials, malicious plugins, and false success states.
  - A package-ownership map identifies Haxe core, TS/native adapters, product-local framework bindings, and Genes escalation criteria.

### `GC-FND.8` — Implement the deterministic `doctor` command

- **Type / priority:** `task` / P1
- **Milestone:** M0
- **Parent:** `GC-FND`
- **Blocked by:** `GC-FND.3`, `GC-FND.5`, `GC-FND.6`
- **Purpose:** Provide the first useful executable and toolchain diagnostic.
- **Acceptance:**
  - `gamecarry doctor --json` reports tool versions, platform capabilities, writable temp space, and supported providers without reading game data.
  - Output schema is stable and tested.
  - Human output is derived from the same typed result.
  - Exit codes distinguish healthy, degraded, unsupported, and internal failure.

## 5.2 Safe plugin substrate

### `GC-PLG.1` — Define and validate the declarative plugin manifest

- **Type / priority:** `task` / P1
- **Milestone:** M0
- **Parent:** `GC-PLG`
- **Blocked by:** `GC-FND.5`
- **Purpose:** Create a versioned game-plugin contract that LLMs can author safely.
- **Acceptance:**
  - Schema covers game identity, platform locators, artifact kinds, includes/excludes, grouping, transforms, restore targets, preconditions, and required host capabilities.
  - Unknown keys follow an explicit compatibility policy.
  - Invalid or over-broad path rules are rejected with source-located diagnostics.
  - Examples include a minimal synthetic game and a rejected malicious manifest.

### `GC-PLG.2` — Enforce capability and path-policy containment

- **Type / priority:** `task` / P0
- **Milestone:** M0–M1
- **Parent:** `GC-PLG`
- **Blocked by:** `GC-PLG.1`, `GC-FND.7`
- **Purpose:** Ensure a plugin cannot gain ambient filesystem, process, network, or credential authority.
- **Acceptance:**
  - Every plan effect refers to a host-granted capability handle, not an arbitrary ambient path or command.
  - Traversal, absolute-path injection, UNC/drive escapes, forbidden roots, and capability escalation fail closed.
  - Downloaded plugins cannot execute JS, Node, shell, Swift, Kotlin, or arbitrary native code.
  - Negative tests demonstrate containment across every supported platform adapter.

### `GC-PLG.3` — Implement deterministic discovery and planning

- **Type / priority:** `task` / P1
- **Milestone:** M1
- **Parent:** `GC-PLG`
- **Blocked by:** `GC-PLG.1`, `GC-PLG.2`
- **Purpose:** Compile a plugin plus platform facts into typed inventory and effect-free plans.
- **Acceptance:**
  - Discovery is read-only and returns evidence for each detected artifact.
  - Repeated planning over the same snapshot produces byte-identical plans.
  - Unsupported and uncertain findings remain explicit instead of becoming wildcard copies.
  - Plan validation is independent of the plugin planner.

### `GC-PLG.4` — Implement plugin package, installation, and trust levels

- **Type / priority:** `task` / P1
- **Milestone:** M2–M5
- **Parent:** `GC-PLG`
- **Blocked by:** `GC-PLG.1`, `GC-PLG.2`
- **Purpose:** Allow built-in, local-developer, generated-candidate, and later signed-catalog plugins without conflating trust.
- **Acceptance:**
  - Plugin packages have deterministic content hashes and version metadata.
  - Trust level is visible in CLI/UI and operation receipts.
  - Generated candidates cannot be promoted silently.
  - Install/uninstall never mutates game data.
  - Signature verification is a separable future capability rather than fake security in MVP.

### `GC-PLG.5` — Build plugin fixture, lint, and dry-run harness

- **Type / priority:** `task` / P1
- **Milestone:** M1
- **Parent:** `GC-PLG`
- **Blocked by:** `GC-PLG.3`, `GC-FND.6`
- **Purpose:** Make plugin development deterministic and friendly to coding agents.
- **Acceptance:**
  - A plugin can be tested entirely against synthetic filesystem snapshots.
  - Harness emits inventory, plans, portability report, diagnostics, and expected receipts without effects.
  - Golden fixtures are stable across platforms.
  - A single command validates schema, paths, fixtures, and determinism.

### `GC-PLG.6` — Implement redacted read-only probe capture

- **Type / priority:** `task` / P0
- **Milestone:** M5
- **Parent:** `GC-PLG`
- **Blocked by:** `GC-PLG.2`, `GC-PLG.5`
- **Purpose:** Collect enough evidence for an LLM-assisted plugin while protecting user secrets and content.
- **Acceptance:**
  - Probe defaults to names, sizes, timestamps, hashes, and bounded format metadata—not file bodies.
  - Known credentials, tokens, account IDs, logs, and personal paths are redacted or excluded.
  - User sees and approves the exact probe artifact before export.
  - Probe is signed/hashed locally and declares every omitted field.

### `GC-PLG.7` — Define the LLM candidate-plugin workflow

- **Type / priority:** `task` / P2
- **Milestone:** M5
- **Parent:** `GC-PLG`
- **Blocked by:** `GC-PLG.5`, `GC-PLG.6`
- **Purpose:** Turn documentation and redacted evidence into reviewable candidates rather than trusted executable plugins.
- **Acceptance:**
  - Workflow outputs manifest, fixtures, assumptions, uncertainty, exclusions, and proposed acceptance cases.
  - Candidate starts at generated-candidate trust and cannot perform writes.
  - Promotion requires deterministic lint/dry-run, human disposition, and restore fixtures.
  - No product feature requires a specific hosted LLM vendor.

### `GC-PLG.8` — Prove the substrate with a second file-based game

- **Type / priority:** `task` / P2
- **Milestone:** M5
- **Parent:** `GC-PLG`
- **Blocked by:** `GC-PLG.4`, `GC-PLG.5`, `GC-MC.10`
- **Purpose:** Demonstrate that the architecture is not Minecraft-specific.
- **Acceptance:**
  - A legally uncomplicated file-based game is selected with documented save locations.
  - Its plugin is implemented without changing core domain types for game-specific concepts.
  - Backup, verify, restore, and rollback pass synthetic and real acceptance.
  - Reusable framework packages are reassessed only after this second consumer.

## 5.3 Verified bundle engine

### `GC-BND.1` — Implement the versioned `.gpb` manifest codec

- **Type / priority:** `task` / P1
- **Milestone:** M1
- **Parent:** `GC-BND`
- **Blocked by:** `GC-FND.5`, `GC-PLG.3`
- **Purpose:** Represent one portable bundle with raw artifacts, projections, provenance, and integrity metadata.
- **Acceptance:**
  - Manifest has bundle/schema versions, source installation facts, artifact records, path mapping, projection links, exclusions, compatibility, and receipt references.
  - Canonical serialization is deterministic; values beyond JavaScript's safe-integer range serialize as canonical decimal strings.
  - Paths use normalized archive-relative identifiers rather than host-native strings.
  - In-bundle creation receipt and post-close verification/publication receipts have distinct semantics and no digest cycle.
  - Unknown major versions are rejected before extraction.

### `GC-BND.2` — Implement streaming ZIP64 bundle creation

- **Type / priority:** `task` / P1
- **Milestone:** M1
- **Parent:** `GC-BND`
- **Blocked by:** `GC-BND.1`
- **Purpose:** Create large backups without loading them into memory.
- **Acceptance:**
  - Writer streams files and hashes with bounded memory.
  - ZIP64 activates when needed and ordinary small archives remain interoperable.
  - Sorted payloads/metadata and the creation receipt precede canonical manifest and manifest digest final entries; no duplicate or seek-backpatched manifest is allowed.
  - The closed partial archive is independently verified before destination publication.
  - Cancellation leaves no valid-looking final bundle.
  - Large sparse/synthetic fixtures verify memory bounds.

### `GC-BND.3` — Implement read-only bundle inspection

- **Type / priority:** `task` / P1
- **Milestone:** M1
- **Parent:** `GC-BND`
- **Blocked by:** `GC-BND.1`
- **Purpose:** List and assess a bundle before any extraction or restore.
- **Acceptance:**
  - Inspector reads central metadata and manifest without materializing payloads.
  - It reports schema, game/plugin, source, artifacts, projections, hashes, encryption state, and target compatibility.
  - Malformed and ambiguous archives return typed diagnostics.
  - CLI JSON and UI view models share the same result.

### `GC-BND.4` — Implement safe extraction policy

- **Type / priority:** `task` / P0
- **Milestone:** M1
- **Parent:** `GC-BND`
- **Blocked by:** `GC-BND.3`, `GC-PLG.2`
- **Purpose:** Prevent archive-controlled writes outside staging and other extraction attacks.
- **Acceptance:**
  - Absolute paths, `..`, drive/UNC roots, NULs, invalid separators, symlinks/hardlinks, duplicate normalized names, case collisions, and Unicode-normalization collisions fail closed.
  - Entry-count, expanded-size, per-entry-size, and compression-ratio limits are enforced before or during extraction.
  - All writes remain beneath an opaque staging capability.
  - A hostile corpus proves each rejection.

### `GC-BND.5` — Implement independent integrity verification

- **Type / priority:** `task` / P0
- **Milestone:** M1
- **Parent:** `GC-BND`
- **Blocked by:** `GC-BND.2`, `GC-BND.3`
- **Purpose:** Prove that a completed bundle contains the bytes declared by its manifest.
- **Acceptance:**
  - Verifier streams every selected payload and compares SHA-256 and size.
  - Missing, extra, duplicate, truncated, modified, or ambiguous entries fail.
  - Verification can run without game installation access.
  - A successful post-close result is a durable typed catalog/sidecar receipt referencing bundle and manifest digests; it does not rewrite the immutable bundle.
  - Opening/inspection alone never yields `verified`, and hashes are documented as integrity rather than publisher-authenticity proof.

### `GC-BND.6` — Implement progress, cancellation, and operation receipts

- **Type / priority:** `task` / P1
- **Milestone:** M1
- **Parent:** `GC-BND`
- **Blocked by:** `GC-BND.2`, `GC-BND.5`
- **Purpose:** Expose long-running engine work consistently across CLI, Electron, and mobile.
- **Acceptance:**
  - Events have operation IDs, monotonic sequence numbers, phase, item, bytes, and terminal status.
  - Cancellation is cooperative and tested at every phase boundary.
  - Terminal receipts distinguish completed, cancelled, failed, handoff-started, and user-confirmation-required.
  - Secrets and full personal paths are absent from default logs.

### `GC-BND.7` — Implement atomic destination publication and cleanup

- **Type / priority:** `task` / P1
- **Milestone:** M1
- **Parent:** `GC-BND`
- **Blocked by:** `GC-BND.2`, `GC-BND.5`, `GC-STO.1`
- **Purpose:** Ensure partial backups never masquerade as valid final files.
- **Acceptance:**
  - Writer uses a destination-local partial/staging name where supported.
  - Final rename/publication occurs only after verification.
  - Cross-volume/provider limitations produce an explicit weaker-atomicity report and safe fallback.
  - Interrupted partials are discoverable and cleanable without deleting valid bundles.

### `GC-BND.8` — Build the adversarial archive and corruption corpus

- **Type / priority:** `task` / P0
- **Milestone:** M1
- **Parent:** `GC-BND`
- **Blocked by:** `GC-BND.4`, `GC-BND.5`
- **Purpose:** Make archive safety a permanent deterministic gate.
- **Acceptance:**
  - Corpus covers traversal, links, bombs, malformed headers, duplicate entries, collisions, truncation, hash mismatch, extra data, and unknown schemas.
  - Tests run on every PR with bounded resources.
  - At least one implementation-independent fixture is retained for cross-language/native-module parity.
  - No corpus case can write outside a temporary test root.

## 5.4 Transactional restore engine

### `GC-RST.1` — Define restore planning and conflict semantics

- **Type / priority:** `task` / P1
- **Milestone:** M1
- **Parent:** `GC-RST`
- **Blocked by:** `GC-FND.5`, `GC-BND.3`
- **Purpose:** Turn a verified bundle and target installation into an inspectable, effect-free plan.
- **Acceptance:**
  - Plan records compatibility, path mapping, required space, preconditions, conflicts, overwrite/keep/rename choices, and expected post-state.
  - Default conflict policy is non-destructive.
  - Unsupported transforms remain explicit.
  - Plan hash is included in execution receipts.

### `GC-RST.2` — Implement restore preflight and quiescence checks

- **Type / priority:** `task` / P1
- **Milestone:** M1
- **Parent:** `GC-RST`
- **Blocked by:** `GC-RST.1`
- **Purpose:** Refuse unsafe restores before writes begin.
- **Acceptance:**
  - Preflight verifies bundle, target identity/version, required capabilities, available space, permissions, conflicts, and game/process quiescence where supported.
  - Source/target changes after planning invalidate or re-confirm the plan.
  - Warnings and hard blockers are typed separately.
  - A user cannot bypass non-bypassable integrity or containment failures.

### `GC-RST.3` — Implement staging and rollback journal

- **Type / priority:** `task` / P0
- **Milestone:** M1
- **Parent:** `GC-RST`
- **Blocked by:** `GC-RST.2`, `GC-BND.4`
- **Purpose:** Preserve the target’s recoverability before mutating it.
- **Acceptance:**
  - Every write/delete/replace has a journaled inverse or is rejected.
  - Existing targets are copied/moved to protected staging before replacement.
  - Journal is durable enough for crash recovery on desktop.
  - Journal never contains credential material.
  - Recovery can identify incomplete transactions at next startup.

### `GC-RST.4` — Implement commit, verify, and automatic rollback

- **Type / priority:** `task` / P0
- **Milestone:** M1
- **Parent:** `GC-RST`
- **Blocked by:** `GC-RST.3`, `GC-BND.5`
- **Purpose:** Make restore success mean verified post-state, not merely attempted writes.
- **Acceptance:**
  - Executor applies only the approved plan.
  - Post-state is rescanned/hashed against expected artifacts.
  - Any failed commit or verification triggers rollback.
  - Rollback itself is verified and discrepancies are escalated as P0 evidence.
  - Receipt distinguishes restored-and-verified from rolled-back, recovery-needed, or handoff-only.

### `GC-RST.5` — Build deterministic restore fault injection

- **Type / priority:** `task` / P0
- **Milestone:** M1
- **Parent:** `GC-RST`
- **Blocked by:** `GC-RST.4`
- **Purpose:** Prove behavior under crashes and partial I/O failure.
- **Acceptance:**
  - Tests inject failure before/after each journal and write boundary.
  - Cases include no-space, access denied, target mutation, process restart, partial copy, rename failure, and verifier failure.
  - Every case ends in expected new state, verified original state, or an explicit recoverable journal—not silent ambiguity.
  - The matrix runs on CI-supported filesystems and documents platform gaps.

### `GC-RST.6` — Implement restore recovery and history commands

- **Type / priority:** `task` / P1
- **Milestone:** M1
- **Parent:** `GC-RST`
- **Blocked by:** `GC-RST.3`, `GC-RST.4`
- **Purpose:** Let users inspect and resolve interrupted operations.
- **Acceptance:**
  - CLI/application can list incomplete transactions and safe next actions.
  - Resume is offered only where idempotence is proven; otherwise rollback is preferred.
  - History links plan, bundle, target, journal, and terminal receipt IDs.
  - Cleanup refuses to remove evidence required for unresolved recovery.

### `GC-RST.7` — Close synthetic end-to-end backup/restore acceptance

- **Type / priority:** `task` / P1
- **Milestone:** M1
- **Parent:** `GC-RST`
- **Blocked by:** `GC-BND.7`, `GC-BND.8`, `GC-RST.5`, `GC-PLG.5`
- **Purpose:** Prove the engine before touching a real game installation.
- **Acceptance:**
  - A synthetic game fixture is inventoried, backed up, independently verified, restored to a clean target, and byte-compared.
  - Conflict and rollback scenarios pass.
  - A second clean run produces equivalent manifest semantics and deterministic plans.
  - CLI exits and receipts are asserted end-to-end.

## 5.5 Minecraft Bedrock first-party plugin

### `GC-MC.1` — Freeze the Minecraft Bedrock capability matrix

- **Type / priority:** `task` / P1
- **Milestone:** M1
- **Parent:** `GC-MC`
- **Blocked by:** `GC-FND.7`
- **Purpose:** Record exactly what can be discovered, preserved, projected, restored, or only handed off per platform.
- **Acceptance:**
  - Matrix covers current Windows Bedrock, Android, iOS, and console guidance.
  - Each claim is linked to official documentation or marked as empirical/unknown.
  - Version compatibility and downgrade behavior are explicitly not overpromised.
  - Owner accepts the truthful mobile and whole-game limitations.

### `GC-MC.2` — Create synthetic Bedrock fixture families

- **Type / priority:** `task` / P1
- **Milestone:** M1
- **Parent:** `GC-MC`
- **Blocked by:** `GC-MC.1`, `GC-PLG.5`
- **Purpose:** Provide safe, redistributable data for deterministic development.
- **Acceptance:**
  - Fixtures cover worlds, world-local resource/behavior packs, global packs, duplicate UUID/version cases, malformed manifests, Unicode names, and partial worlds.
  - No Marketplace/protected content or personal data is included.
  - Expected inventory, grouping, projections, and restore plans are checked in.
  - Fixture licenses/provenance are documented.

### `GC-MC.3` — Implement current Windows Bedrock installation discovery

- **Type / priority:** `task` / P1
- **Milestone:** M1
- **Parent:** `GC-MC`
- **Blocked by:** `GC-MC.1`, `GC-PLG.3`
- **Purpose:** Find supported installations without hard-wiring one machine’s path.
- **Acceptance:**
  - Discovery supports the documented current `com.mojang` location and uses platform/environment facts safely.
  - Missing, relocated, inaccessible, and multiple candidate installations yield typed diagnostics.
  - Discovery is read-only.
  - Tests use virtualized paths and do not require Minecraft.

### `GC-MC.4` — Implement Bedrock artifact inventory and exclusions

- **Type / priority:** `task` / P1
- **Milestone:** M1
- **Parent:** `GC-MC`
- **Blocked by:** `GC-MC.2`, `GC-MC.3`, `GC-PLG.3`
- **Purpose:** Classify worlds and supported pack families while excluding ambient/private material.
- **Acceptance:**
  - Inventory recognizes `minecraftWorlds`, behavior packs, resource packs, skin packs, and deliberately supported development-pack roots.
  - Each artifact has evidence, size, identity where available, and portability status.
  - Unknown siblings are reported, not silently copied.
  - Caches, logs, credentials, binaries, locks, and protected/uncertain account content are excluded by policy.

### `GC-MC.5` — Preserve world coherence and dependency evidence

- **Type / priority:** `task` / P1
- **Milestone:** M1–M2
- **Parent:** `GC-MC`
- **Blocked by:** `GC-MC.4`
- **Purpose:** Treat a world and its embedded packs/dependencies as a coherent artifact graph.
- **Acceptance:**
  - World-local behavior/resource packs are grouped with the world.
  - Manifest/UUID/version references are parsed defensively and retained as evidence.
  - Missing or ambiguous dependencies produce warnings and reduced portability status.
  - Backup plan never double-mutates shared source files.

### `GC-MC.6` — Generate and validate `.mcworld` projections

- **Type / priority:** `task` / P1
- **Milestone:** M2
- **Parent:** `GC-MC`
- **Blocked by:** `GC-MC.5`, `GC-BND.2`
- **Purpose:** Create standard world import artifacts for mobile and other Bedrock installations.
- **Acceptance:**
  - Projection contains the complete supported world payload at the correct archive root.
  - Generated artifact opens as a valid ZIP and passes internal structural validation.
  - Projection hash and provenance link back to the raw world artifact.
  - Golden tests cover names, embedded packs, large worlds, and malformed inputs.
  - Real Minecraft import is an explicit acceptance step, not inferred from ZIP validity.

### `GC-MC.7` — Generate `.mcpack` and evidence-based `.mcaddon` projections

- **Type / priority:** `task` / P1
- **Milestone:** M2
- **Parent:** `GC-MC`
- **Blocked by:** `GC-MC.4`, `GC-BND.2`
- **Purpose:** Package supported add-ons without inventing unsafe grouping.
- **Acceptance:**
  - Valid behavior/resource packs can become `.mcpack` with preserved manifests.
  - `.mcaddon` is produced only when grouping evidence/policy is satisfied.
  - Duplicate UUID/version and dependency conflicts are reported before export.
  - Raw originals remain preserved separately where direct access exists.

### `GC-MC.8` — Enforce Minecraft privacy, entitlement, and redistribution policy

- **Type / priority:** `task` / P0
- **Milestone:** M1–M2
- **Parent:** `GC-MC`
- **Blocked by:** `GC-MC.1`, `GC-MC.4`
- **Purpose:** Prevent GameCarry from becoming a binary/credential/protected-content copier.
- **Acceptance:**
  - Plugin never captures the Minecraft application, launcher, store package, account tokens, credentials, or payment data.
  - Marketplace/protected-content policy is conservative and visible to users.
  - For the game itself, output is an official reinstall/account/Realms recipe rather than copied binaries.
  - Tests prove forbidden path classes cannot enter a plan.

### `GC-MC.9` — Run owner-provided redacted real-install inventory study

- **Type / priority:** `task` / P1
- **Milestone:** M2
- **Parent:** `GC-MC`
- **Blocked by:** `GC-MC.4`, `GC-PLG.6`
- **Purpose:** Validate assumptions against a real current Windows installation without ingesting secrets into the repository.
- **Acceptance:**
  - The owner approves a redacted probe before sharing.
  - Every observed directory is dispositioned as supported, excluded, unknown, or future.
  - New scope becomes linked Beads rather than silent glob expansion.
  - No personal world bytes or protected Marketplace payloads are committed.

### `GC-MC.10` — Close real Windows backup/restore and mobile-projection acceptance

- **Type / priority:** `task` / P1
- **Milestone:** M2–M3
- **Parent:** `GC-MC`
- **Blocked by:** `GC-MC.6`, `GC-MC.7`, `GC-MC.8`, `GC-MC.9`, `GC-RST.7`
- **Purpose:** Prove the first game end-to-end.
- **Acceptance:**
  - A supported real Windows installation is inventoried and backed up while quiescent.
  - Bundle independently verifies.
  - Restore to a separate compatible Windows installation/profile is verified without corrupting the source.
  - At least one generated world projection imports through Minecraft’s standard flow.
  - All unsupported items are present in the capability report and final receipt.

## 5.6 Storage, cloud, and encryption

### `GC-STO.1` — Implement the storage-provider port and local filesystem provider

- **Type / priority:** `task` / P1
- **Milestone:** M0–M1
- **Parent:** `GC-STO`
- **Blocked by:** `GC-FND.5`
- **Purpose:** Abstract bundle destinations without leaking provider paths into core plans.
- **Acceptance:**
  - Port supports create/read/list/stat/delete-partial/atomic-finalize capabilities explicitly.
  - Local provider streams data and reports filesystem atomicity/capacity facts.
  - Provider errors map to typed, retry-aware diagnostics.
  - Core tests use an in-memory/fake provider.

### `GC-STO.2` — Implement the local operation catalog

- **Type / priority:** `task` / P1
- **Milestone:** M1
- **Parent:** `GC-STO`
- **Blocked by:** `GC-STO.1`, `GC-BND.6`
- **Purpose:** Remember bundles and operation receipts without introducing a server.
- **Acceptance:**
  - An atomic, versioned local catalog records bundle IDs, destinations, receipts, and unresolved recovery journals.
  - Catalog rebuild from bundle/receipt evidence is possible where practical.
  - Corruption does not delete bundle data.
  - SQLite is deferred until measured concurrency/query needs justify it.

### `GC-STO.3` — Implement secure credential-store adapters

- **Type / priority:** `task` / P0
- **Milestone:** M4
- **Parent:** `GC-STO`
- **Blocked by:** `GC-STO.1`, `GC-FND.7`
- **Purpose:** Keep OAuth tokens out of manifests, logs, source, and plain local storage.
- **Acceptance:**
  - Desktop uses an OS-backed credential facility; mobile uses the supported secure native storage facility.
  - Tokens are referenced by opaque IDs from Haxe/core code.
  - Revocation/logout deletes provider credentials and invalidates sessions.
  - Secret scanner and negative log tests cover token-shaped values.

### `GC-STO.4` — Implement Google OAuth and resumable Drive provider

- **Type / priority:** `task` / P2
- **Milestone:** M4
- **Parent:** `GC-STO`
- **Blocked by:** `GC-STO.3`, `GC-BND.7`
- **Purpose:** Transfer large bundles reliably to user-owned Google Drive storage.
- **Acceptance:**
  - Installed-app/mobile OAuth uses PKCE and least-privilege scopes.
  - Large uploads use resumable sessions and provider-valid chunking.
  - Download streams to a partial destination and verifies before publication.
  - Interrupted upload/download resumes or fails with a safe retry receipt.
  - No provider token enters a `.gpb`.

### `GC-STO.5` — Implement Dropbox OAuth and upload-session provider

- **Type / priority:** `task` / P2
- **Milestone:** M4
- **Parent:** `GC-STO`
- **Blocked by:** `GC-STO.3`, `GC-BND.7`
- **Purpose:** Transfer large bundles reliably to user-owned Dropbox storage.
- **Acceptance:**
  - OAuth uses PKCE/refresh behavior appropriate to a public client and least-privilege scopes.
  - Large files use upload sessions rather than one-shot upload.
  - Session expiry/restart and chunk retry are tested.
  - Round-trip download verifies the original bundle hash.

### `GC-STO.6` — Run provider interruption and round-trip conformance

- **Type / priority:** `task` / P1
- **Milestone:** M4
- **Parent:** `GC-STO`
- **Blocked by:** `GC-STO.4`, `GC-STO.5`
- **Purpose:** Prove cloud adapters preserve bytes and honest operation state.
- **Acceptance:**
  - Conformance suite injects network loss, app restart, expired auth, quota failure, duplicate retry, and remote modification.
  - Every successful round trip independently verifies bundle hash and manifest.
  - No failed transfer publishes a valid-looking local or remote final object.
  - Provider-specific limitations are surfaced in capability reports.

### `GC-STO.7` — Resolve and review end-to-end bundle encryption

- **Type / priority:** `task` / P0
- **Milestone:** M4
- **Parent:** `GC-STO`
- **Blocked by:** `GC-BND.5`, `GC-STO.3`
- **Purpose:** Add encryption only through a reviewed, interoperable design—not custom cryptography.
- **Acceptance:**
  - ADR selects a standard construction/library, key derivation, metadata exposure, recovery story, and streaming format.
  - Threat model covers password loss, nonce misuse, partial files, metadata leakage, and mobile interoperability.
  - Independent security review approves the design before release.
  - Until approval, UI labels cloud backups as plaintext and requires explicit consent.

## 5.7 CLI and Electron desktop

### `GC-DESK.1` — Implement complete headless CLI surfaces

- **Type / priority:** `task` / P1
- **Milestone:** M1
- **Parent:** `GC-DESK`
- **Blocked by:** `GC-FND.8`, `GC-RST.7`, `GC-MC.4`
- **Purpose:** Make every core operation scriptable and testable before desktop UI dependency.
- **Acceptance:**
  - Commands include doctor, games, installations, inventory, plan-backup, backup, inspect, verify, plan-restore, restore, recover, plugins, and providers.
  - Every command supports stable JSON output and documented exit codes.
  - Destructive commands require explicit approved plan/flags and never infer overwrite consent.
  - End-to-end tests exercise stdout, stderr, cancellation, and receipts.

### `GC-DESK.2` — Bootstrap a hardened Electron shell

- **Type / priority:** `task` / P0
- **Milestone:** M2
- **Parent:** `GC-DESK`
- **Blocked by:** `GC-FND.4`, `GC-FND.7`
- **Purpose:** Create the desktop process boundary without exposing Node to the renderer.
- **Acceptance:**
  - Renderer has Node integration disabled, context isolation enabled, sandboxing enabled where supported, and a strict CSP.
  - Preload exports a small immutable API only.
  - Navigation, window creation, permission, protocol, and external-link handlers are allowlisted.
  - Security regression tests/checks fail when unsafe Electron options are introduced.

### `GC-DESK.3` — Implement typed desktop command/event RPC

- **Type / priority:** `task` / P1
- **Milestone:** M2
- **Parent:** `GC-DESK`
- **Blocked by:** `GC-DESK.2`, `GC-FND.5`
- **Purpose:** Share command and progress semantics without moving file bytes through renderer IPC.
- **Acceptance:**
  - RPC codecs derive from/version with core contracts.
  - All renderer inputs are validated in the privileged process.
  - Events preserve operation ordering and cancellation.
  - Large payload paths/handles remain opaque and bytes stay in the worker/provider layer.

### `GC-DESK.4` — Run the engine in an Electron utility process

- **Type / priority:** `task` / P1
- **Milestone:** M2
- **Parent:** `GC-DESK`
- **Blocked by:** `GC-DESK.3`, `GC-DESK.1`
- **Purpose:** Isolate scan/hash/archive/restore work from the UI and main process.
- **Acceptance:**
  - Utility process hosts the same application services used by the CLI.
  - Crash, restart, cancellation, and progress forwarding are tested.
  - Main process can identify unresolved restore journals after worker failure.
  - No plugin receives direct Electron APIs.

### `GC-DESK.5` — Build inventory, capability, and backup desktop UX

- **Type / priority:** `task` / P1
- **Milestone:** M2
- **Parent:** `GC-DESK`
- **Blocked by:** `GC-DESK.4`, `GC-MC.5`, `GC-BND.7`
- **Purpose:** Let a nontechnical user understand and create a backup safely.
- **Acceptance:**
  - UI shows installation, artifact categories, included/excluded/unsupported items, target portability, destination, estimated size, and quiescence warnings.
  - User reviews a plan before effects.
  - Progress survives window refresh/reconnect.
  - Completion links to inspect/verify receipt rather than generic success.

### `GC-DESK.6` — Build bundle inspector and transactional restore desktop UX

- **Type / priority:** `task` / P1
- **Milestone:** M2
- **Parent:** `GC-DESK`
- **Blocked by:** `GC-DESK.4`, `GC-RST.6`, `GC-BND.3`
- **Purpose:** Expose verification, conflict handling, rollback, and recovery honestly.
- **Acceptance:**
  - Opening a bundle never restores it.
  - UI verifies before enabling direct restore, presents conflicts and target compatibility, and requires approved choices.
  - Rollback/recovery states are prominent and actionable.
  - Handoff-only artifacts are never labeled restored.

### `GC-DESK.7` — Package and smoke-test the Windows desktop application

- **Type / priority:** `task` / P1
- **Milestone:** M2
- **Parent:** `GC-DESK`
- **Blocked by:** `GC-DESK.5`, `GC-DESK.6`, `GC-MC.10`
- **Purpose:** Produce an installable artifact for the initial real platform.
- **Acceptance:**
  - Electron Forge/Vite packaging is reproducible from a clean checkout.
  - Installed build runs doctor, inventory, backup, inspect, verify, and restore acceptance.
  - Signing strategy and updater policy are documented even if development builds are initially unsigned.
  - Package contains no user fixtures, credentials, or unowned game files.

## 5.8 Expo mobile import assistant

### `GC-MOB.1` — Bootstrap Expo/React Native development builds

- **Type / priority:** `task` / P1
- **Milestone:** M3
- **Parent:** `GC-MOB`
- **Blocked by:** `GC-FND.1`, `GC-FND.5`
- **Purpose:** Create mobile shells that use supported Expo document/file flows first and can add a local native module only when evidence requires it.
- **Acceptance:**
  - Expo app builds through development-build/prebuild workflow for Android and iOS.
  - Expo Go is not treated as the OAuth or optional-local-module acceptance environment.
  - Native folders can be regenerated deterministically from configuration where feasible.
  - Minimum OS versions are recorded.

### `GC-MOB.2` — Prove Haxe-authored React Native bindings through Genes

- **Type / priority:** `task` / P1
- **Milestone:** M3
- **Parent:** `GC-MOB`
- **Blocked by:** `GC-MOB.1`, `GC-FND.3`
- **Purpose:** Exercise strict TS/HXX against core React Native and Expo packages before broad UI work.
- **Acceptance:**
  - Haxe-authored screen renders native primitives and handles typed events/hooks.
  - At least one Expo package and navigation boundary is consumed through typed imports/externs.
  - Generated TS passes strict compile and runtime smoke on both platforms.
  - Any generic Genes defect follows the downstream reduction/escalation loop.

### `GC-MOB.3` — Implement the Expo document and file-handle adapter

- **Type / priority:** `task` / P1
- **Milestone:** M3
- **Parent:** `GC-MOB`
- **Blocked by:** `GC-MOB.1`, `GC-MOB.2`, `GC-FND.7`
- **Purpose:** Bridge Android SAF and iOS document flows through supported Expo APIs first, without pretending arbitrary private-path access.
- **Acceptance:**
  - The adapter uses Expo FileSystem, DocumentPicker, and Sharing where their documented contracts satisfy the operation.
  - Haxe receives opaque references plus explicit capabilities, not unrestricted private paths.
  - iOS open-in-place/file-sharing configuration and large-file copy behavior are explicitly tested.
  - Android never requests unsupported traversal of another app’s `Android/data` as the baseline.

### `GC-MOB.4` — Resolve safe mobile archive/hash implementation and conformance

- **Type / priority:** `task` / P0
- **Milestone:** M3
- **Parent:** `GC-MOB`
- **Blocked by:** `GC-MOB.3`, `GC-BND.8`
- **Purpose:** Meet bounded-memory ZIP64 inspection, extraction, and hashing without assuming custom native code is required.
- **Acceptance:**
  - A measured spike evaluates Expo FileSystem streams/FileHandle plus vetted archive options against large and adversarial fixtures.
  - The chosen implementation enforces the same normalized-path, collision, link, size, count, and compression-ratio policy as desktop.
  - If supported Expo/JS paths are insufficient, an ADR authorizes the smallest local Expo Module and adds focused Swift/Kotlin conformance tests.
  - No whole-bundle JavaScript memory copy is allowed; cancellation, progress, and typed errors are preserved.

### `GC-MOB.5` — Build mobile bundle open, inspect, and verify UX

- **Type / priority:** `task` / P1
- **Milestone:** M3
- **Parent:** `GC-MOB`
- **Blocked by:** `GC-MOB.4`, `GC-BND.3`, `GC-BND.5`
- **Purpose:** Let users safely understand a desktop-created bundle on mobile.
- **Acceptance:**
  - User can open from Files/SAF/document provider.
  - App displays game, source, artifacts, portable projections, unsupported items, size, and integrity state.
  - Verification runs before extraction/handoff.
  - App can save/copy a selected bundle through a document-provider destination.

### `GC-MOB.6` — Implement Minecraft projection extraction and handoff queue

- **Type / priority:** `task` / P1
- **Milestone:** M3
- **Parent:** `GC-MOB`
- **Blocked by:** `GC-MOB.4`, `GC-MOB.5`, `GC-MC.6`, `GC-MC.7`
- **Purpose:** Restore through the standard Bedrock file-open/import flow where private storage is inaccessible.
- **Acceptance:**
  - User selects supported `.mcworld`/`.mcpack`/`.mcaddon` projections from a verified bundle.
  - Each item is safely extracted to temporary app-owned storage and handed to the OS/Minecraft.
  - Queue survives app foreground/background transitions as platform permits.
  - Receipt records `handoff_started` and requests user confirmation; it never claims verified game import without evidence.

### `GC-MOB.7` — Implement mobile cleanup and storage-pressure handling

- **Type / priority:** `task` / P1
- **Milestone:** M3
- **Parent:** `GC-MOB`
- **Blocked by:** `GC-MOB.4`, `GC-MOB.6`
- **Purpose:** Prevent temporary imports and failed operations from exhausting device storage.
- **Acceptance:**
  - Preflight estimates space before extraction.
  - Temporary files are operation-scoped and cleaned after success/cancel/failure according to evidence retention rules.
  - App can list and safely clear abandoned non-journal temporaries.
  - Low-space behavior is tested.

### `GC-MOB.8` — Close Android and iOS real-device acceptance

- **Type / priority:** `task` / P1
- **Milestone:** M3
- **Parent:** `GC-MOB`
- **Blocked by:** `GC-MOB.5`, `GC-MOB.6`, `GC-MOB.7`, `GC-MC.10`
- **Purpose:** Prove the honest cross-device Minecraft flow on one real device per platform.
- **Acceptance:**
  - Each device opens and verifies a desktop-created `.gpb` from a supported document source.
  - At least one world is handed to Minecraft and user-confirmed imported.
  - An add-on flow is tested or explicitly dispositioned if platform/game behavior blocks it.
  - Receipts and UI use handoff/import-confirmation semantics correctly.
  - No private Minecraft sandbox traversal is used.

## 5.9 Quality, security, and release

### `GC-QA.1` — Create the test pyramid and platform conformance matrix

- **Type / priority:** `task` / P1
- **Milestone:** M0–M1
- **Parent:** `GC-QA`
- **Blocked by:** `GC-FND.6`, `GC-FND.7`
- **Purpose:** Assign every risk to an executable proof layer.
- **Acceptance:**
  - Matrix maps contract/unit/property/fixture/integration/packaged/device/manual tests to each platform and milestone.
  - Synthetic fixtures are the default; real game data is never required in CI.
  - Generated TypeScript review and strict type negatives are included for Genes boundaries.
  - Required clean gates are documented per Bead type.

### `GC-QA.2` — Automate security and secret-leakage regression gates

- **Type / priority:** `task` / P0
- **Milestone:** M1–M4
- **Parent:** `GC-QA`
- **Blocked by:** `GC-FND.7`, `GC-PLG.2`, `GC-BND.8`
- **Purpose:** Keep containment failures release-blocking.
- **Acceptance:**
  - CI covers archive attacks, plugin capability bypass, forbidden paths, malicious manifests, token/log redaction, dependency vulnerabilities, and unsafe Electron configuration.
  - Security failures are non-flaky and resource-bounded.
  - False positives have documented narrow suppressions, never broad disabled gates.
  - P0 findings block all releases.

### `GC-QA.3` — Define privacy, diagnostics, and telemetry defaults

- **Type / priority:** `task` / P1
- **Milestone:** M2–M3
- **Parent:** `GC-QA`
- **Blocked by:** `GC-FND.7`, `GC-STO.2`
- **Purpose:** Make local-first and no-secret behavior visible and testable.
- **Acceptance:**
  - Telemetry is absent/off by default in MVP.
  - Diagnostics use redacted logical identifiers unless the user explicitly exports a reviewed support bundle.
  - Privacy notice explains local processing, provider OAuth, plugin probes, and excluded credentials.
  - Logs have retention/cleanup controls.

### `GC-QA.4` — Prepare user and plugin-author documentation

- **Type / priority:** `task` / P1
- **Milestone:** M2–M5
- **Parent:** `GC-QA`
- **Blocked by:** `GC-DESK.7`, `GC-MOB.8`, `GC-PLG.5`
- **Purpose:** Document safe operation and extension without overpromising portability.
- **Acceptance:**
  - User docs cover backup, verify, Windows restore, mobile handoff, conflicts, recovery, and limitations.
  - Plugin docs cover schema, capabilities, fixtures, trust, LLM candidates, and prohibition on arbitrary execution.
  - Minecraft docs distinguish user-created content, account entitlements, Marketplace limitations, and game reinstall.
  - Examples are tested or version-pinned.

### `GC-QA.5` — Perform independent exact-commit closure review

- **Type / priority:** `task` / P0
- **Milestone:** M2–M5
- **Parent:** `GC-QA`
- **Blocked by:** `GC-DESK.7`, `GC-MOB.8`, `GC-QA.2`
- **Purpose:** Require adversarial review of data-moving and security boundaries before release.
- **Acceptance:**
  - Review target is an exact commit with source/patch provenance.
  - Reviewer covers archive safety, restore rollback, capability containment, credentials, mobile status honesty, and license boundaries.
  - All Blocker/Major findings are dispositioned with exact fix evidence.
  - Review result and counts are attached to the release gate.

### `GC-QA.6` — Close the MVP release gate

- **Type / priority:** `task` / P1
- **Milestone:** M3
- **Parent:** `GC-QA`
- **Blocked by:** `GC-DESK.7`, `GC-MOB.8`, `GC-QA.3`, `GC-QA.4`, `GC-QA.5`
- **Purpose:** Release only after the promised Minecraft flow is proven.
- **Acceptance:**
  - All M0–M3 exit criteria pass from a clean release candidate.
  - No open P0 and no undispositioned Major review finding remains.
  - Windows backup/verify/restore and Android+iOS open/verify/handoff evidence is attached.
  - Known unsupported artifacts/platforms are documented in-product.
  - Rollback/recovery drill and bundle corruption drill pass.

## 5.10 Install recipes and selective whole-game portability

### `GC-INST.1` — Define the launcher/store reinstall recipe model

- **Type / priority:** `task` / P2
- **Milestone:** M6
- **Parent:** `GC-INST`
- **Blocked by:** `GC-FND.5`, `GC-MC.8`
- **Purpose:** Represent game reinstallation separately from copying installed binaries.
- **Acceptance:**
  - Recipe can identify store/launcher/product, platform, required sign-in, optional DLC/mod steps, and user confirmations without credentials.
  - Minecraft recipe points to official reinstall/account/Realms flows.
  - Recipe execution is guided by default and cannot bypass entitlement checks.

### `GC-INST.2` — Implement whole-game portability legal and technical gate

- **Type / priority:** `task` / P0
- **Milestone:** M6
- **Parent:** `GC-INST`
- **Blocked by:** `GC-INST.1`, `GC-FND.7`
- **Purpose:** Prevent plugins from enabling prohibited binary capture or DRM bypass.
- **Acceptance:**
  - Capability enum distinguishes Forbidden, InstallRecipeOnly, UserOwnedCopyAllowedSamePlatform, and PortableDistributionKnown.
  - A plugin must provide documented license/platform evidence and owner approval before binary capture capability is enabled.
  - Anti-cheat, DRM, entitlement, protected-store packages, and secrets are hard exclusions.
  - Minecraft remains InstallRecipeOnly.

### `GC-INST.3` — Pilot a permitted DRM-free same-platform portable install

- **Type / priority:** `task` / P3
- **Milestone:** M6
- **Parent:** `GC-INST`
- **Blocked by:** `GC-INST.2`, `GC-PLG.8`
- **Purpose:** Test whole-installation portability only on a legally and technically suitable game.
- **Acceptance:**
  - Selected game explicitly permits user copying/backup and has no bypass requirement.
  - Plugin separates immutable game files, user data, dependencies, and machine-local configuration.
  - Restore validates platform/architecture and never claims cross-platform binary compatibility.
  - Real acceptance includes launch after restore and uninstall/cleanup behavior.

### `GC-INST.4` — Reassess reusable framework package extraction

- **Type / priority:** `task` / P2
- **Milestone:** M5–M6
- **Parent:** `GC-INST`
- **Blocked by:** `GC-PLG.8`, `GC-MOB.8`, `GC-DESK.7`
- **Purpose:** Decide whether product-local Electron/Expo bindings have earned a separate Genes ecosystem home.
- **Acceptance:**
  - At least two real consumers or a clearly generic repeated contract justify extraction.
  - Candidate package list distinguishes raw bindings, safe framework helpers, and product-specific services.
  - Genes compiler core receives only compiler/interoperability fixes; framework packages live in a separate repository or clearly separate package workspace.
  - Migration preserves downstream acceptance and independent releases.

## 6. Recommended first seeding batch

Seed only these records in the first Codex session:

- `GC-ROOT` — GameCarry product
- `GC-FND` — Foundation, contracts, and downstream Genes acceptance
- `GC-PLG` — Safe plugin substrate
- `GC-STO` — Storage, cloud, and encryption
- `GC-QA` — Quality, security, and release
- `GC-FND.1` — Bootstrap the downstream monorepo and Beads safely
- `GC-FND.2` — Pin and record the Genes consumer toolchain
- `GC-FND.3` — Prove Haxe to strict TypeScript in a Node CLI
- `GC-FND.5` — Define executable core contracts and codecs
- `GC-FND.6` — Establish deterministic CI and clean-build gates
- `GC-FND.7` — Record architecture, authority, and threat-model ADRs
- `GC-FND.8` — Implement the deterministic `doctor` command
- `GC-PLG.1` — Define and validate the declarative plugin manifest
- `GC-STO.1` — Implement the storage-provider port and local filesystem provider
- `GC-QA.1` — Create the test pyramid and platform conformance matrix

After seeding, the first ready implementation task should be `GC-FND.1`; the first compiler acceptance task should be `GC-FND.3`. Do not seed the entire M4–M6 backlog into the live database unless it improves current dependency visibility.

## 7. Per-Bead execution and closure receipt

Every implementation Bead should carry this working contract:

1. Claim atomically after confirming it is ready.
2. Restate scope, non-goals, dependencies, and acceptance.
3. Add the smallest failing executable contract or fixture.
4. Implement RED → GREEN → REFACTOR.
5. Run focused proof, changed-scope proof, then the appropriate clean gate.
6. Inspect generated strict TypeScript whenever the Haxe/Genes boundary changes.
7. For archive, restore, plugin trust, credentials, or native file access, attach adversarial/fault evidence and request independent exact-commit review.
8. Record commands, results, exact commit, relevant artifacts/receipts, review disposition, and remaining limitations in the Bead.
9. Close only after the code is landed according to the repository’s merge policy and dependent work can safely consume it.

Suggested closure note:

```text
Implemented:
Acceptance evidence:
Focused commands/results:
Clean gate:
Generated-output review:
Security/fault evidence:
Independent review:
Commit/PR:
Known limitations / follow-up Beads:
```

## 8. Genes escalation template

A GameCarry task must not casually mutate Genes. When a compiler/interoperability gap is suspected:

1. Keep the failing downstream fixture in GameCarry.
2. Reduce it to the smallest package-neutral Haxe/TypeScript case.
3. File a Bead in the Genes repository containing expected behavior, generated output, strict TypeScript/runtime failure, and downstream impact.
4. Implement the generic change under Genes’ own test/review workflow.
5. Pin the fixed Genes revision in GameCarry.
6. Delete any temporary downstream workaround and rerun the original acceptance.

Candidates for eventual ecosystem packages—only after evidence—include raw Electron externs, safe Electron shell/RPC helpers, React Native/Expo externs, and Expo native-module bridge contracts. GameCarry backup logic, game plugins, manifests, restore policy, and cloud services remain product-owned.

## 9. Graph validation checklist

This plan contains **84 records**: **11 epic/root records** and **73 executable tasks**.

Before implementation and before each milestone close:

```sh
bd dep cycles
bd lint
bd ready --json
bd blocked
```

The generated plan was checked for missing handles and dependency cycles. Parent hierarchy is intentionally separate from blocking edges.
