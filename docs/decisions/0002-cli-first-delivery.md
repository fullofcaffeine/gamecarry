# ADR 0002: Deliver the CLI before graphical workflows

- **Status:** Accepted
- **Date:** 2026-07-31
- **Decision owner:** GameCarry
- **Tracked by:** `GC-FND.3`, `GC-FND.8`, `GC-CLI.*`

## Context

Backup and restore correctness depends on deterministic planning, explicit
effects, progress, cancellation, rollback, and truthful receipts. Starting with
screens would make those semantics harder to test and could hide uncertainty
behind optimistic UI state.

Plugin authors and automated fixtures also need a headless way to validate,
test, and dry-run manifests.

## Decision

Implement and prove the engine through a first-class CLI before Electron or Expo
workflows call it.

The CLI is not a disposable demo. It consumes the same typed contracts and
application use cases as later shells. Human-readable output is derived from the
same typed result as `--json`; it is not a second source of truth.

Mutating commands require explicit plans and noninteractive conflict policies.
There is no implicit overwrite option. Exit codes distinguish healthy, degraded,
unsupported, user-cancelled, operation-failed, and internal-failure states where
applicable.

## Why

- Commands are deterministic and easy to run in CI and synthetic fixtures.
- JSON receipts make false-success behavior observable.
- The CLI exercises real package/runtime boundaries without Electron privilege.
- Plugin validation and dry-run workflows become useful before GUI work.
- Later UIs become clients of proven use cases rather than owners of hidden
  business logic.

## Consequences

- CLI contracts are stable product APIs and need versioning/tests.
- UI-specific work starts later, after the core has executable evidence.
- Some interactions that are natural in a GUI require explicit command options.
- Electron and Expo must not bypass engine validation because the UI already
  collected similar information.

## Alternatives considered

### Electron screens first

Rejected. It couples unproven effects to a privileged shell and makes automation
and failure reproduction harder.

### Internal test harness only

Rejected. A real CLI creates a useful user/developer surface and honest runtime
pressure that unit-only harnesses miss.

## Revisit when

Do not reverse the ordering decision. Individual capabilities may later be
mobile-only or GUI-only when their host API requires it, but their semantic
result and failure states still belong in shared typed contracts.
