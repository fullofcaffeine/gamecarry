# ADR 0004: Preserve raw payloads alongside portable projections

- **Status:** Accepted
- **Date:** 2026-07-31
- **Decision owner:** GameCarry bundle and plugin layers
- **Tracked by:** `GC-BND.*`, game-specific projection Beads

## Context

The representation with the highest same-platform fidelity is often not the
representation another device can import. A Minecraft world directory may be the
best source for a direct Windows restore, while a validated `.mcworld` file is
useful for Android/iOS native import.

Keeping only the portable form can discard metadata or game-specific details.
Keeping only the raw form makes the backup less useful across platforms.

## Decision

When source access and policy permit it, a Game Portable Bundle (`.gpb`) stores:

- the exact raw payload as the fidelity authority for compatible direct restore;
  and
- zero or more derived portable projections for target-native workflows.

A projection never replaces or silently rewrites the raw authority. Every
projection records its source artifact ID, projection kind, transform version
and digest, validation result, and known loss/exclusion information.

Bundle inspection and restore planning present raw and projection choices
explicitly. A target uses the raw payload only when the plugin declares direct
compatibility. A native-import target uses a validated projection. Unknown or
failed projections remain visible and cannot downgrade the raw artifact's
verification state.

Account-managed or protected content is recorded as a reference/instruction, not
copied as if local bytes were entitlement authority.

## Why

This preserves maximum recoverability while supporting real cross-device use. It
also keeps transformation claims auditable: users can see what was copied
exactly, what was derived, and what may have been lost.

## Consequences

- Bundles can be larger than projection-only archives.
- Verification covers raw and projected entries independently.
- Projection failures may produce a verified bundle with an explicit portability
  limitation, not a fake total failure or silent success.
- Restores must choose a representation through typed compatibility policy.
- Transforms require versioning, digests, fixtures, and deterministic output.

## Alternatives considered

### Portable projection only

Rejected. It can lose the best same-platform recovery source and obscure
transform loss.

### Raw payload only

Rejected. It prevents supported mobile/native import workflows.

### Treat projection as an equivalent copy

Rejected. Derived data may be lossy or target-specific and must retain its
provenance.

## Revisit when

Storage pressure may justify user-selectable policies, incremental storage, or
deduplication in a later bundle version. Any change must preserve explicit
authority/provenance and cannot retroactively call a projection “raw.”
