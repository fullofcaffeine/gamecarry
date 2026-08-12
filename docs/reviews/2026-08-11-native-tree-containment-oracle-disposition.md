# Oracle disposition: native plugin tree containment

- **Review date:** 2026-08-11
- **Target:** Bead `gc-d5s.2.3`
- **Reviewed commit:** `7190389`
- **Oracle request:** `orq_20260811T075600Z_ab57f1bb`
- **Prompt SHA-256:**
  `2de2cebba59a19a62819185a54cfa5d4cfd9b360a16cca644a7f605a1414cd84`
- **Bundle SHA-256:**
  `288593f2c95dd48ad3fe85d88b359b9932ea18bc9536f1a4c210f49ee71853b3`
- **Oracle model evidence:** selected and observed GPT-5.6 Pro
- **Local processor:** `gpt-5.6-sol` at `xhigh`
- **Disposition:** accept the session-helper design and stage the work before
  native support

## Why this record exists

A downloaded plugin can ask GameCarry to inspect files below an approved game
directory. The plugin must not receive a native path or general filesystem
access.

The current code validates logical paths and creates private host sessions. It
does not yet prove safe recursive access on a real filesystem. Every current
platform therefore reports that recursive plugin access is unsupported.

The Oracle reviewed the smallest native boundary that can prove containment.
Containment means that every opened object stays below the exact approved
directory object. A pathname prefix does not prove this property during races.

This record classifies the Oracle advice against the current repository. The
Oracle response is planning evidence. It does not enable a platform or replace
local tests.

## Small mental model

The approved plan contains logical names only:

```text
logical root + closed relative segments + fixed limits
```

Trusted application code privately maps the logical root to one native
directory. A short-lived helper process opens that directory once and keeps the
native handle.

```text
approved plan
  -> one private FilesystemReadSession
  -> one helper process
  -> one pinned root directory
  -> one-component relative opens
  -> digest facts or no evidence
```

The helper process is the native session. If the helper exits, the session is
finished. A retry needs a new approved execution and a new root binding.

## Local baseline

The current source proves these facts:

- `PluginSessionFactory` binding methods return synchronous values.
- `HostGrantBinder.bindBackup()` and `bindRestore()` also return synchronous
  values.
- A real native helper cannot finish startup and root checks through this
  synchronous contract without blocking Node.
- `BoundExecution.cancel()` records cancellation and notifies the active
  session.
- `BoundExecution.finish()` still accepts a later `Observed` result.
- Therefore, cancellation can occur before settlement and still produce an
  observed receipt.
- The path decoder rejects traversal, absolute paths, backslashes, NUL bytes,
  alternate streams, trailing aliases, and Windows device names.
- The decoder does not define Unicode normalization or finite segment and
  pattern-count limits.
- `PlatformContainmentReport` version 1 can express unsupported reasons only.
- All current platform factories reject every plugin requirement before an
  effect starts.

The exact-head `pnpm ci:verify` gate passed before this review. It generated
5,449 deterministic files with this SHA-256:

```text
1a566054f6c8cb6aba4be3614ceb38f1c73b1faf20cb5cc47e21ab1ba4273691
```

No native helper, native runtime probe, or real APFS attack corpus exists yet.

## Oracle claim disposition

### Retained

#### Use one helper process for one read session

One helper process will own one pinned root and one active operation. It will
not expose a session registry, reconnect, restart, root change, generic path
command, shell command, or write command.

This design isolates native crashes from Node and Electron. It also avoids a
global native authority service.

The Node host will start a fixed packaged executable with private pipes. It will
not use a shell, `PATH`, plugin data, command-line roots, or environment roots.

#### Bind sessions asynchronously

The factory must return `Future<SessionBindResult<T>>`. The binder must return
`Future<BindExecutionResult>`.

The binder will create sessions in order. It will return `BoundExecution` only
after every session is ready. If a later bind fails, it will close all earlier
sessions.

Current unsupported and test factories can return `Future.sync(...)`. This
change prepares the contract without enabling native access.

#### Add a cancellation settlement barrier

An active effect will record whether cancellation arrived before the binder
settled the receipt. A later native `Observed` result will become
`Uncertain(HostUncertain)` and will contain no evidence.

This rule does not depend on helper behavior. It closes a confirmed race in the
current Haxe code.

#### Add a versioned support state

A new report version will use a closed state:

```text
Unsupported(reason)
Supported(profileId)
```

Version 1 will not gain an empty reason or a boolean shortcut. Every current
platform will stay unsupported during contract and transport preparation.

#### Use a closed native protocol

The protocol will use fixed binary frames and closed message types. It will
support root binding, exact reads, and deterministic tree enumeration only.

The protocol will not carry plugin IDs, native handles, raw errors, or file
bytes. Haxe will own public outcomes and canonical evidence records.

#### Keep the first platform claim narrow

The first candidate is local APFS on Darwin 24.x. The exact profile will stay
unsupported until real runtime probes and attack tests pass.

Linux and Windows will need separate native implementations and real operating
system tests. One platform cannot inherit another platform's support claim.

### Retained with qualifications

#### Canonical names and finite limits

The plan needs one Unicode normalization rule, exact case, and finite resource
limits. The proposed NFC policy and limits are a sound starting point.

The Haxe and native implementations must share known-answer fixtures. The
implementation must also preserve valid Unicode scalar values without weakly
typed target shortcuts.

The exact frozen limits remain provisional until the contract implementation
proves that every supported target can enforce them identically.

#### Handle-relative operating system designs

The macOS, Linux, and Windows syscall designs are credible candidates. They are
not repository facts and they do not authorize support.

Each native backend must compile and exercise every required primitive on its
exact support host. Any missing primitive or uncertain filesystem property must
produce `HostUnsupported` without a fallback.

#### Digest-only first result

The current session contract can return a verified evidence digest. It cannot
return a typed file inventory.

The first native slice can close containment and digest evidence only. A typed
inventory needs a separate evidence-artifact design.

### Deferred

- The Linux `openat2()` backend is deferred until a Linux 6.8+ ext4 lane exists.
- The Windows `NtCreateFile` backend is deferred until a real NTFS lane exists.
- A reusable native helper package is deferred until GameCarry proves the seam
  and a second consumer proves a product-neutral API.
- Renderer integration is deferred. The Electron renderer must never receive a
  root, helper, process handle, file handle, or file bytes.
- Typed discovery evidence is deferred to a separate reviewed contract.
- Signed and notarized distribution is deferred because the current host lacks
  the complete release toolchain.

### Resolved helper build input

The proving-ground helper uses Rust 1.96.0 and Cargo 1.96.0. The repository pins
both complete commit identities in `config/toolchain.json`. The crate also has
`rust-toolchain.toml`, a committed `Cargo.lock`, and locked builds. A build
script checks the exact commits because a direct system or Homebrew Cargo binary
does not enforce a Rustup override.

This selects a memory-safe native implementation language. It does not make a
filesystem profile supported. Signed release packaging remains separate work.

### Rejected

- A Node-API add-on is not the first seam. A native crash terminates the Node
  host and weakens cancellation isolation.
- An application-wide helper daemon is rejected. It needs a global authority
  registry, reconnect rules, and stale-session rules.
- One helper for each effect is rejected. It reopens the root for each operation
  instead of retaining one approved object.
- `path.join`, `realpath`, and pathname-prefix checks are rejected as authority.
- A fallback to weaker path APIs is rejected.
- Generic native `open`, `read`, `stat`, descriptor, process, shell, and write
  commands are rejected.
- Broad `Dynamic`, `Any`, `unknown`, `any`, reflection, unchecked casts, and raw
  target injection are rejected for this boundary.

### Owner decisions before native support

The following choices do not block the contract-readiness work:

1. Select checkpoint-stable hard-link checks or require continuous temporal
   uniqueness. Continuous uniqueness needs stronger filesystem exclusion.
2. Decide whether the slice closes digest evidence only. The local
   recommendation is yes.
3. Reject roots that require a macOS firmlink in version 1, or prove a trusted
   non-firmlink base. The local recommendation is to reject them.
4. Approve Darwin 24.x with local APFS as the only first candidate profile.
5. Define synchronous `close()` as immediate authority revocation. It will not
   prove that the helper process was fully reaped.
6. Freeze the resource limits before protocol version 1 becomes supported.

## Integrated plan

The work will use three stages. A stage cannot claim support before its own
evidence is complete.

### Stage 1: contract readiness

1. Add the canonical name and finite-limit policy.
2. Make session binding asynchronous and preserve all-or-nothing cleanup.
3. Add the cancellation settlement barrier.
4. Add the versioned support state and closed native outcome codes.
5. Keep every current platform unsupported.

### Stage 2: disabled helper seam

1. Add the fixed framed protocol and helper skeleton.
2. Add the asynchronous Node transport.
3. Add the Haxe read-session facade.
4. Add crash, protocol, cancellation, and redaction fixtures.
5. Keep every runtime profile unsupported.

### Stage 3: real macOS APFS proof

1. Add strict root binding and runtime feature checks.
2. Add one-component handle-relative traversal.
3. Add deterministic file and tree hashing.
4. Run the full APFS attack and race corpus.
5. Enable the exact profile only in the final support-switch commit.

## Stop conditions

Stop and keep the profile unsupported if any of these conditions occurs:

- A descendant operation uses a joined or absolute pathname.
- The implementation uses a weaker fallback after a strict primitive fails.
- A native root enters a plan, receipt, renderer message, argument, environment
  value, or diagnostic.
- A plugin or renderer can select the helper or root.
- Cancellation, mutation, a crash, a partial frame, or an uncertain close can
  produce observed evidence.
- The hard-link guarantee is described more strongly than the tests prove.
- A supported profile lacks real link, mount, race, Unicode, cancellation, and
  crash tests.
- The implementation needs broad weak typing or shell execution.

## Implementation checkpoint

Stages 1 and the first half of Stage 2 are now implemented locally:

- asynchronous binding and the cancellation settlement barrier;
- versioned unsupported support reports;
- fixed binary envelopes and incremental frame decoding;
- closed version-one bodies shared by Haxe and Rust;
- a powerless Rust helper that emits only `Hello(0)` and rejects all input;
- a Node host that selects only its packaged executable;
- an asynchronous Haxe transport that exposes no process or path authority.

The helper body deliberately excludes plan IDs, effect IDs, logical root IDs,
native paths, raw errors, and file bytes. The Node host accepts no executable,
arguments, environment, working directory, or root. It does not expose a PID,
child process, helper path, or stderr text.

The next Stage 2 slice is the Haxe read-session facade and its crash,
cancellation, and redaction matrix. Private root inheritance and every real
filesystem operation remain Stage 3 work.

## Verification status and unresolved gaps

The Oracle response is complete and has valid GPT-5.6 Pro evidence. The local
review reproduced the synchronous-binding limitation and cancellation race in
the exact-head source.

The earlier exact-head repository gate is green. Each implemented checkpoint
also requires its own focused and full local gates before commit. No native
support claim is valid yet. The Haxe read-session facade, native root binding,
real filesystem operations, runtime probes, APFS attacks, signed packaging, and
support switch remain incomplete.
