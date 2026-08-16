# GameCarry engine (Haxe)

This package owns effect-free backup and restore coordination. The first slice
binds a validated plugin plan to private host sessions. It does not read files,
write files, inspect processes, or resolve native paths.

## Why this boundary exists

A plugin plan can say: “read the logical save root.” It must not carry a path
such as `C:\\Users\\...`, a file handle, a shell command, or a callback. Those
values would let durable plugin data become host authority.

`HostGrantBinder` keeps the two concepts separate:

1. The strict contract codec creates a deterministic plan with logical
   requirements and exact effects.
2. Trusted host policy approves the exact plan digest, requirement IDs, and
   effect IDs.
3. A trusted session factory resolves each approved requirement to one narrow,
   request-local session.
4. `BoundExecution` stores those sessions privately. A caller can only select an
   effect that already exists in the frozen plan.

For example, this is allowed:

```haxe
switch execution.execute(execution.effectIds()[0]) {
  case Started(receipt): receipt.handle(showReceipt);
  case Rejected(problem): showProblem(problem);
}
```

There is intentionally no API such as:

```haxe
execution.readPath("/some/path");
execution.runCommand("anything");
execution.execute(effectId, replacementPayload);
```

The effect ID is only a selector inside one `BoundExecution`. It is not a
portable grant. An ID from another execution cannot substitute new effect data,
and a completed effect cannot run again.

JSON inspection returns only a non-replayable execution reference with the
execution ID and plan digest. It excludes the frozen plan and every host
session. No API accepts that inspection record to recreate an execution.

## Receipt meaning

An effect receipt reports what one narrow session observed. It binds the
execution ID, plan digest, and effect ID. It also records whether cancellation
was requested. Evidence uses a validated SHA-256 identity. Closed problem kinds
cannot carry a native path, credential, or raw host error.

`observed` does not mean that a complete backup or restore is verified. A later
engine state machine must validate all required artifacts and observations
before it makes that larger claim.

`BundleVerifier` now owns that distinction for `.gpb` archives. A native reader
reports streamed entry digests, but Haxe compares them with the manifest.

The verifier creates a canonical receipt only after every entry settles. A
separate publisher must store and reread those exact bytes before the result can
report `verified` or durable `invalid` evidence.

The publisher is a trusted host capability. A structural summary object or an
arbitrary publisher implementation is not receipt authority.

See [`docs/BUNDLE_VERIFICATION.md`](../../docs/BUNDLE_VERIFICATION.md) for the
complete flow and limitations.

`BundleVerificationOperation` now runs this verifier through the shared
operation-event contract. Native code reports byte deltas. Haxe owns sequence
numbers, sampled progress, path redaction, and the terminal operation receipt.

The operation receipt links the durable bundle-verification receipt when one
exists. A completed operation can still link an `invalid` verification result.
See [`docs/OPERATION_EVENTS.md`](../../docs/OPERATION_EVENTS.md) for this split.

`close()` attempts every private session once. Its result reports uncertainty if
any session throws while closing. A later call does not repeat the close and
returns the same close status.

Session binding is asynchronous and sequential. A factory can complete native
startup and root checks before it returns a session. If a later bind fails, the
binder closes every session that was already opened.

Cancellation has a settlement barrier. If cancellation arrives before an effect
receipt settles, a later observed host result becomes uncertain and contains no
evidence digest.

## Current limit

This package defines and tests the authority lifecycle with fake sessions only.
Native adapters must report `unsupported` until they can prove the required
containment on each platform.

## Current platform reports

`CurrentPlatformContainmentReports` names all native boundaries that could be
mistaken for plugin authority:

- Node storage manages one-level bundle objects, not recursive game data.
- The Electron renderer is presentation-only.
- Expo admits one user-selected document, not a directory tree.

Report version 2 uses `Unsupported(reason)` or `Supported(profileId)` for each
capability. Every current field is unsupported. A future profile ID must name
one exact operating system and filesystem guarantee with native evidence.

All three reports use `UnsupportedPlatformPluginSessionFactory`. The factory has
no native host dependency. It returns `HostUnsupported` for read, write, and
process requirements before it creates a session. One shared conformance suite
runs these checks in strict TypeScript and classic JavaScript.

Downloaded plugins are declarative data and never execute as JavaScript. Code
that imports generated engine internals is part of the trusted host. Haxe
privacy and typed ports define the supported API; they are not a JavaScript
sandbox for hostile executable plugins.

## Disabled native tree-reader protocol

`gamecarry.engine.plugin.native.NativeTreeProtocol` defines the first fixed
binary envelope for a future strict native tree reader. The frame has a 16-byte
little-endian header, the product-neutral `CSTR` magic, protocol major 1, one of
nine closed message types, a payload length, and an operation sequence. A
complete frame cannot exceed 1 MiB.

The companion `NativeTreeConversation` permits this sequence only:

```text
helper Hello(0)
client BindRoot(0)
helper Ready(0) or BindRejected(0)

client EnumerateTree(n) or ReadExact(n)
helper ObservedFacts(n), EffectFailed(n), or EffectUncertain(n)
```

The root can bind once. Only one effect can run at a time. A wrong sequence,
unexpected message, duplicate terminal result, oversized frame, truncated frame,
or trailing byte faults the conversation. Cancellation and close will close the
private pipes and terminate the helper; they are not generic protocol commands.

`NativeTreePayload` defines the version-one bodies. Setup bodies are empty.
Enumeration bodies contain only closed globs and finite limits. Exact-read
bodies contain only relative segments, a byte limit, and an optional expected
digest. Terminal bodies contain only a SHA-256 digest or one closed outcome
code. They cannot represent a plugin ID, effect ID, logical root ID, native
path, native handle, file bytes, or raw error text.

`NativeTreeFrameStream` reads arbitrary pipe chunks. It accepts split headers,
split payloads, and more than one frame in one chunk. It retains at most one
frame and rejects a partial frame when the pipe closes.

`NativeTreeConversation` owns both envelopes and bodies. Callers provide a typed
`EnumerateTreeEffect` or `ReadExactEffect`; they cannot replace its wire
payload. Helper replies become a typed digest or closed outcome before they
leave the conversation.

This code is preparation only. It does not receive a native root, read a file,
or enable a containment profile. Every current platform remains unsupported
until a real helper, runtime probes, and the APFS attack corpus pass.
