# ADR 0006: Mobile restore uses verified native handoff

- **Status:** Accepted
- **Date:** 2026-07-31
- **Decision owner:** GameCarry mobile/application layers
- **Tracked by:** `GC-MOB.*`, game-specific mobile import Beads

## Context

Normal Android/iOS applications cannot assume direct access to another game's
private storage. Minecraft Bedrock already supports native import of formats
such as `.mcworld` and `.mcpack`. The mobile product should use supported OS and
game flows without claiming access or success it cannot observe.

## Decision

Mobile GameCarry opens a user-selected `.gpb` through a document-provider
handle, verifies the bundle, and lists compatible portable projections. For each
selected item it:

1. extracts into bounded app-owned temporary storage;
2. verifies size, digest, and projection metadata;
3. presents the artifact and known limitations to the user;
4. hands one native import file at a time to the OS/game using supported
   document/open/share APIs; and
5. records exactly what the OS handoff accepted and what remains unverified.

The application does not manufacture private game paths, batch-copy into game
sandboxes, or claim that invoking an OS intent proves the game imported the
artifact. “Handoff accepted” and “import verified in game” are distinct receipt
states. The latter is used only when a later supported observation can prove it.

If the user cancels or the target declines an item, later items do not start
silently. Temporary files are cleaned according to explicit lifecycle rules, and
resumability/retry never upgrades an uncertain prior handoff to success.

The raw payload remains available inside the bundle for compatible desktop
restore; mobile uses only validated projections it can hand to a supported
native flow.

## Why

This matches mobile sandbox reality and gives the user an actionable flow
without pretending GameCarry controls the target game's importer. Sequential
handoff also makes per-item errors and user decisions visible.

## Consequences

- Some flows require repeated user interaction.
- A receipt may end as handed-off/unconfirmed rather than restored.
- GameCarry cannot roll back mutations performed inside another app after the
  handoff.
- Projection validation and honest status language are product requirements.
- Opaque document/provider handles remain platform facts; shared Haxe code does
  not construct arbitrary URIs or paths.

## Alternatives considered

### Direct private-tree restore

Rejected as the baseline. It is unavailable or unreliable for ordinary
store-distributed applications and would encourage platform-control bypasses.

### Mark success when the OS accepts an open/share request

Rejected. Acceptance only proves the handoff was initiated, not that the game
completed or retained an import.

### Hand every artifact to the OS at once

Rejected for v1. Sequential handling preserves clear item-level state and user
control.

## Revisit when

A supported target API provides authenticated batch import or observable final
status. Any revision must preserve per-item receipts and cannot rely on private
filesystem access or undocumented intents.
