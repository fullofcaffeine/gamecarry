# Independent architecture review: plugin capability containment

- **Review date:** 2026-08-11
- **Target:** Bead `gc-d5s.2.2`
- **Reviewed commit:** `88f9b87e03effeab78dfe34556995d378f0aae0d`
- **Oracle request:** `orq_20260811T075627Z_c593e843`
- **Disposition:** use exact plan requirements with private request-local
  sessions

## Why this record exists

GameCarry accepts downloaded plugin files as untrusted data. A plugin can ask
GameCarry to find or copy game files. A valid plugin must never receive direct
filesystem, process, network, or credential access.

The existing decoder rejects dangerous path text and unknown operations. That
decoder is an admission check. It does not grant permission to use a path.

The missing design concerned the next boundary. GameCarry needs deterministic
plans, but a saved plan must not contain live host permission. This review
defines how a plan requests access without becoming authority.

The Oracle used the exact request and bundle recorded above. Caf-oracle proved
that the selected and observed ChatGPT model was Pro. The local processor used
`gpt-5.6-sol` with `xhigh` reasoning, as required by the request ledger.

## Local baseline

The following repository facts were checked again after the response arrived:

- `PluginManifestCodec` rejects traversal, absolute paths, backslashes, NUL
  bytes, empty segments, root-wide globs, and unknown operational fields.
- `BackupPlan` stores broad capability strings and an `operationId`.
- `RestorePlan` stores broad restore actions and an `operationId`.
- The general plan decoder accepts unknown fields from later minor versions.
- `PlatformLocator.name` and `processAbsent.subject` are free strings.
- `OperationReceipt` cannot describe exact effect evidence or partial recovery.
- The PRD says that desktop IPC carries handles, which is too broad.
- The Node storage adapter protects a one-level object store. It does not prove
  safe recursive traversal of an untrusted game directory.

These facts match the review. No plugin executor exists yet. Therefore, the
current code has no live capability bypass, but it cannot safely gain one.

## Small mental model

The durable plan stores a request:

```text
read files below logical root game-data
```

The trusted host creates permission only after approval:

```text
plan request + user approval + current host facts
  -> one private BoundExecution
  -> one narrow filesystem session
```

The caller can only ask that bound execution to run a known effect ID. The
caller cannot replace the root, path, operation, adapter, or conflict policy.

The durable plan, effect ID, requirement ID, and execution ID are labels. A
label is not permission. Only the live private session can perform an effect.

## Oracle claim disposition

### Retained

1. **Plans store requirements, not grants.**

   A serialized plan can contain logical roots, exact effect records, bounds,
   and requirement IDs. It cannot contain native paths, URIs, descriptors,
   callbacks, adapter objects, credentials, or bearer tokens.

2. **One private `BoundExecution` owns all live authority.**

   The trusted host creates it for one execution attempt. It owns
   capability-specific sessions and the exact validated effect records.

3. **Execution accepts only an `EffectId`.**

   `BoundExecution` looks up the frozen effect and its bound session. The caller
   cannot supply replacement effect data during execution.

4. **Downloaded plugins use trusted host-fact IDs.**

   A plugin cannot send a raw environment variable, registry key, process
   pattern, package command, executable path, URL, or credential name.

5. **Operational plans use closed schemas.**

   An executor must reject unknown operational fields and unsupported plan
   versions. Forward-compatible data belongs in an explicit non-operational
   extension field.

6. **Plan identity differs from execution identity.**

   Canonical plan bytes produce `PlanDigest`. Each binding attempt receives a
   fresh `ExecutionId` and fresh sessions.

7. **Receipts describe each effect truthfully.**

   A progress event, adapter return, exit code, file close, or provider commit
   does not prove a verified result.

8. **A path-only Node fallback stays disabled.**

   `realpath`, prefix checks, and final-component `O_NOFOLLOW` do not protect
   every parent component from link, mount, or rename races.

9. **Every platform advertises only proved guarantees.**

   An adapter either passes the shared conformance suite or returns
   `Unsupported` before it attempts an effect.

### Retained with a smaller scope

1. **The P0 task defines plan v2 contracts, but not a full planner.**

   `GC-PLG.2` needs exact plan shapes because the binder must validate them.
   `GC-PLG.3` still owns deterministic discovery and plan production.

2. **The P0 task defines a binder, but not native directory traversal.**

   The binder and fake sessions will prove authority lifecycle and substitution
   rejection. Current platform adapters will report `Unsupported` for recursive
   plugin effects.

3. **The first trusted host catalog stays minimal.**

   The first contract needs only IDs used by the synthetic fixture. New IDs
   require reviewed application mappings and focused tests.

4. **The existing `PluginExtensions` escape remains a JSON boundary.**

   It stays non-operational and cannot enter planning, binding, dispatch,
   approval, or path matching. Tests must enforce this confinement.

### Rejected

1. A global capability registry or public `resolveGrant(id)` API.
2. A plan that contains a real grant or native path.
3. A generic session with `open(path)` or `execute(kind, payload)`.
4. A generic object-capability framework or arbitrary effect language.
5. A path-policy-only executor.
6. A platform guarantee that is stronger than its conformance evidence.
7. Broad `Dynamic`, `Any`, reflection, or unchecked casts in ordinary code.

### Deferred

The following work does not block this P0 architecture boundary:

- Native handle-relative filesystem helpers for Windows, macOS, and Linux.
- Real plugin discovery and deterministic planner implementation.
- Bundle creation, extraction, verification, and publication.
- Restore journals, rollback, and conflict handling.
- Mobile provider adapters and native modules.
- Cloud transfer and credentials.
- Plugin package signatures and trust catalogs.
- procedural, JavaScript, native-code, or WebAssembly plugins.

## Resolved owner decisions

1. `gc-d5s.2.2` can close while real plugin effects report `Unsupported`. No
   live effect can start until its adapter passes conformance.
2. Native desktop filesystem helpers belong to later live-discovery work.
3. New operational schemas use v2. Existing v1 plans cannot authorize effects.
4. Generic known folders require a literal child path. A root-wide request
   remains invalid unless a trusted detector already supplies a narrow root.
5. Persisted Android URI access and iOS bookmarks remain private adapter data.
   Each execution still creates fresh sessions.
6. The unshipped plugin wire name `filesystem.write_granted` becomes
   `filesystem.write`. Its internal type remains a request, not a grant.

## Integrated implementation plan

This security change will use one focused PR with three reviewable commits.

### Commit 1: exact serializable requests

- Add codec-owned IDs, relative paths, and a closed glob model.
- Add trusted host-fact IDs and a minimal catalog port.
- Add closed backup-plan v2 and restore-plan v2 effect records.
- Separate required built-in features from host grant requirements.
- Remove execution IDs, approval, native paths, and grants from plan bytes.
- Reject unknown operational fields and unsupported plan versions.
- Correct the PRD and plugin documentation.

### Commit 2: request-local authority and evidence

- Create a private strict plan snapshot by encoding and decoding before
  approval.
- Add exact approval binding to the plan digest and requirements.
- Add private `BoundExecution` creation through `HostGrantBinder`.
- Add capability-specific session ports.
- Add one-execution lifecycle, cancellation, close, and replay rejection.
- Add effect-level receipts and redacted diagnostics.
- Validate evidence digests and convert thrown host failures to `uncertain`.

### Commit 3: fail-closed platform conformance

- Add a finite containment-guarantee vocabulary.
- Add one shared conformance suite for platform adapters.
- Make every current platform adapter return `Unsupported` before an effect.
- Prove that unsupported adapters perform zero filesystem or process calls.
- Clarify Electron and Expo boundaries in nearby documentation.
- Record native handle-relative helpers as a later blocked task.

## Required evidence

The focused test matrix will cover:

- Traversal, absolute paths, drive paths, UNC paths, NUL bytes, and aliases.
- The closed glob grammar and root-wide request rejection.
- Arbitrary environment, registry, process, package, URL, and command names.
- Deterministic plan bytes and digests.
- Unknown operational fields and unsupported plan versions.
- Effect, requirement, root, target, adapter, and conflict-policy substitution.
- Stale, copied, guessed, cross-request, closed, cancelled, and crashed IDs.
- One-execution session ownership.
- Cancellation before and after an attempted effect.
- Adapter success without an independent observation.
- Redaction of paths, URIs, credentials, usernames, and native errors.
- Zero-effect `Unsupported` results for current platform adapters.
- Strict generated TypeScript and classic JavaScript parity.
- cold and warm compiler-server isolation.

The complete local repository gate must pass on one unchanged commit. Hosted
GitHub Actions are not acceptance evidence for this private repository.

## Stop conditions

Stop the implementation if it requires any of these designs:

- Serialized authority, native paths, URIs, credentials, commands, or handles.
- A public grant resolver or bearer token.
- Caller-supplied replacement effect data.
- A session that can move to another execution.
- Raw plugin strings passed to host-fact or command APIs.
- Broad weak typing or generated-text inference.
- Path-only recursive filesystem execution.
- Silent downgrade of containment or publication guarantees.
- success claims without exact observations and terminal receipts.

## Adoption status

This disposition used direct source inspection at commit `88f9b87`. The prior
exact-commit `pnpm ci:verify` gate passed before this review.

The first implementation slice now defines and tests the exact version-2 plan
contracts. Its focused Haxe, strict TypeScript, and runtime test passed. The
repository formatting and secret checks also passed. The determinism gate
reproduced 4,996 generated files with digest
`52de0e11c38df9b53d7cd01f976609315724801d368b3ddf82e60ba03129686f`.

Commit `2d09419` added the binder, request-local sessions, effect receipts,
cancellation, and close semantics. The focused Haxe, strict TypeScript, classic
JavaScript, negative API, neighboring contract, format, and secret gates passed.
The determinism gate included the new engine outputs and reproduced 5,433 files
with digest `75f142c556af64059d05d46b8b5297b5547ce07d7f1ec7b177340c1add75ecc4`.

The current final slice adds explicit fail-closed reports for Node storage, the
Electron renderer, and Expo-selected documents. It does not add native plugin
effects.

The Oracle did not run repository commands. Its Node, Android, and iOS claims
remain design input. Platform adapters must prove those claims with local
conformance tests before they advertise support.
