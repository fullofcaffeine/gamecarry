# Architecture decision records

Architecture decision records (ADRs) explain choices that later code is expected
to preserve. They are not task trackers: Beads records whether the
implementation work is open, blocked, or complete.

A **Bead** is one durable project task in the repository's `bd` tracker. ADRs
say what rule implementation must preserve; Beads say when that implementation
work is actually finished and where its evidence lives.

Each ADR has one of these states:

- **Accepted:** current implementation policy;
- **Superseded:** retained for history but replaced by a named ADR;
- **Deferred:** deliberately undecided until stated evidence exists; or
- **Rejected:** considered and not selected.

Changing an accepted decision requires a new ADR that names the old one and the
evidence that changed. Editing the old rationale until history looks tidy would
make later security reviews less trustworthy.

## Current decisions

| ADR                                                          | Decision                                                                                   | Status   |
| ------------------------------------------------------------ | ------------------------------------------------------------------------------------------ | -------- |
| [0001](0001-electron-and-expo-shells.md)                     | Electron desktop and Expo mobile shells around a shell-neutral Haxe core                   | Accepted |
| [0002](0002-cli-first-delivery.md)                           | Prove plans, effects, and receipts through the CLI before GUI workflows                    | Accepted |
| [0003](0003-downstream-genes-ownership.md)                   | Keep product policy downstream and escalate only generic compiler defects                  | Accepted |
| [0004](0004-raw-and-portable-payloads.md)                    | Preserve raw fidelity authority alongside derived portable projections                     | Accepted |
| [0005](0005-declarative-plugin-boundary.md)                  | Downloaded plugins are declarative data with capability requests, not code                 | Accepted |
| [0006](0006-mobile-handoff-semantics.md)                     | Mobile performs verified, sequential native handoff without claiming private-tree access   | Accepted |
| [0007](0007-product-local-trpc-proof.md)                     | Prove Haxe-first RPC through a bounded product-local adapter before extracting a framework | Accepted |
| [0008](0008-gamecarry-ops-dogfood.md)                        | Dogfood product-local Cafops mechanics with a guarded path to Cafetera extraction          | Accepted |
| [0009](0009-product-local-cafauth-proof.md)                  | Keep cafauth portable while adapting Better Auth through one bounded Hono host             | Accepted |
| [0010](0010-optional-cloud-service-and-browser-companion.md) | Keep GameCarry Cloud optional and separate metadata, bytes, and local effects              | Accepted |
| [0011](0011-local-environment-mirrors.md)                    | Progressively prove named realizations, promotion, and state transfer from one system      | Proposed |
| [0012](0012-owner-only-selected-folder-read.md)              | Read one user-selected folder through plain Node for the owner-only first release          | Accepted |
| [0013](0013-extract-into-a-new-folder.md)                    | Extract a verified bundle into one new folder through plain Node                           | Proposed |
| [0014](0014-snapshot-of-the-players-part.md)                 | Define a snapshot as the player's part of one game, and build it after restore             | Accepted |
| [0015](0015-byte-work-on-a-phone.md)                         | Keep the ZIP rules in Haxe, and give only the byte work on a phone to a native module      | Proposed |

These records extract durable decisions from the implementation PRD. The PRD
remains the design baseline, while Beads remains the live work authority.
