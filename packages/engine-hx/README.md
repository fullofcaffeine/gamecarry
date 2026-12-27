# GameCarry engine (Haxe)

This package owns effect-free backup and restore coordination. The first slice
binds a validated plugin plan to private host sessions. It does not read files,
write files, inspect processes, or resolve native paths.

## Deterministic discovery planning

`PluginDiscoveryPlanner.planDiscovery` converts one validated plugin manifest
and one selected installation into a version-2 backup plan. The plan requests
only read access and process observation. It does not perform either action.

For the synthetic Windows fixture, this manifest input:

```json
{
  "id": "game-data",
  "locator": {
    "kind": "knownFolder",
    "name": "roamingAppData",
    "relativePath": "SyntheticGame"
  }
}
```

produces a logical requirement like this:

```json
{
  "id": "read:game-data",
  "kind": "filesystemRead",
  "rootId": "game-data",
  "locator": {
    "kind": "knownFolder",
    "catalogId": "roamingAppData",
    "below": "SyntheticGame"
  },
  "minimumContainment": "nativeHandleRelativeStrict"
}
```

`SyntheticGame` is a relative request below a reviewed known folder. It is not
the user's resolved directory. A later approved host session owns that private
resolution.

The planner keeps the manifest order and creates stable requirement and effect
IDs from validated manifest IDs. It sends its generated JSON through the strict
authority-plan codec before it returns a plan. As a result, the returned plan is
a copied and validated snapshot with a deterministic SHA-256 digest.

The planner also returns a discovery definition. This record freezes the product
meaning that the authority plan does not contain.

For example, the authority plan can permit this observation:

```json
{
  "effectId": "enumerate:saves",
  "rootId": "game-data",
  "includes": ["saves/*"]
}
```

The matching discovery definition records how GameCarry will interpret the
admitted result:

```json
{
  "ruleId": "saves",
  "effectId": "enumerate:saves",
  "rootId": "game-data",
  "artifactKind": "save.world",
  "grouping": "eachMatch",
  "transforms": ["identity"]
}
```

The first record limits what a future host adapter can observe. The second
record tells pure Haxe code how to create artifact candidates from those facts.

The strict definition codec binds the plugin, platform, root, and every effect
to the matching authority plan. It rejects a mismatched pair before use.

The codec copies each sequence before it calculates the definition digest. Haxe
and generated TypeScript expose those sequences through read-only types. Later
host code cannot change the definition by retaining a source-array reference.

Neither record is host evidence. `gamecarry.tree-observation@1` is the first
strict audit record for one claimed-complete enumerate-tree effect. It cites
both exact digests, the execution, requirement, effect, and logical root.

The observation contains exact relative path bytes, directory facts, and
regular-file sizes. It does not contain native paths, links, special files, or
file-content hashes. Its codec also checks the approved matchers and limits.

Version 1 uses the conservative `portableAsciiExact@1` path policy. It rejects
all non-ASCII names until a pinned Unicode table has cross-language evidence.
See [the tree-observation guide](../../docs/TREE_OBSERVATIONS.md).

The record is durable audit data. It does not prove helper completion or provide
the live freshness lease that later backup planning requires. No current
platform can produce an admitted live observation.

The first slice supports known-folder roots and contained enumeration rules. A
`processAbsent` condition adds an exact process-observation request.

The discovery definition freezes the expected `absent` state and affected rules.
It does not infer either fact from a process name or generated text.

`gamecarry.process-observation@1` records only a reviewed catalog identity and
an `absent` or `present` state. It contains no PID, executable, command, native
path, or raw host result.

The engine admits that record only with the exact observed receipt from the same
open execution. Candidate projection requires and consumes the one-use process
lease. A present process produces a normal blocked outcome.

The candidate set cites the exact process evidence. Its pure codec can recompute
the complete tree-and-process relationship without creating live authority. See
[the process-observation guide](../../docs/PROCESS_OBSERVATIONS.md).

Environment and package locators, `pathExists`, and JSON-field conditions fail
closed until their reviewed catalogs and exact observation contracts exist.
Enumeration does not claim that an arbitrary marker path exists.

The planner re-encodes and strictly decodes the complete manifest before it
reads any rule. This matters because decoded Haxe records remain mutable. A
caller cannot remove a required capability or change a reference after the first
decode and then use the changed record to mint a plan.

The manifest and authority-plan codecs use one `PluginMatcherGrammar` parser.
Includes must start with a literal directory. Exclusions can start with a
whole-segment wildcard, but no matcher can select the complete granted root.

This planner still produces requests, not host evidence.

## Portable ZIP files

`gamecarry.engine.archive` reads and writes ZIP files in Haxe, for a host
without the Node.js libraries. The Android application uses it. The desktop does
not.

- `ZipReader` reads the list and opens an entry. It has the checks of the
  Node.js reader, such as equal names in the list and in the local header. It
  has one more rule: each byte belongs to exactly one entry, to the list, or to
  the end record. So two entries cannot share bytes, and no bytes are hidden.
- `Utf8Text` is the only way from bytes to a text. `Bytes.toString` of Haxe ends
  at the first zero byte in JavaScript.
- `ZipScan` reads a complete file: its digest, its list, and each content. The
  caller gets the small texts first, and it can refuse the file before the scan
  reads any other content.
- `ZipCopy` and `ZipWriter` make a new file from the compressed bytes of another
  one. Each size is in front of the content, so a program can read the file from
  the front.
- `SteppedWork` runs the work in small steps, asks before each step if it is
  cancelled, and gives the host a turn.

The host gives random reads, an append, and an `ArchiveCodec` for SHA-256,
CRC-32, and DEFLATE. `HaxeArchiveCodec` works on each target.
[Decision 0015](../../docs/decisions/0015-byte-work-on-a-phone.md) says why it
is too slow for a phone.

`ArchiveBundleReader` connects this code with `BundleVerifier`. It checks the
total uncompressed payload against the host's limit before reading metadata. It
then compares the list with the manifest before reading any world file. The code
does not support ZIP64 or more than one disk.

`FinalFileName` and `SourceFolderLimits` have the limits for names and paths,
the same on each host.

## Raw bundle planning

`RawBundlePlanner.plan` turns one observed folder into the finished input of
`BundleWriterPlanner.prepare`. It owns the rules that are the same for each
game:

- each file is one raw payload entry or one stated exclusion;
- a folder without a payload file is a stated exclusion, because the bundle
  format stores files only;
- archive paths, totals, and digests are derived, not supplied; and
- the input order has no effect on the result.

A game package supplies the meaning: the artifact, the files that must stay out,
and the warnings. The calling operation supplies the identities, the time, and
the digest of the running build.

The plan digest names the decisions. It does not include the bundle identity or
the time, so two plans of one unchanged folder have the same plan digest.

## Extraction planning

`BundleExtractionPlanner.plan` turns one checked manifest into the list of files
and folders of one new folder. It refuses two names that differ only in letter
case, a file and a folder with one name, a bundle with more than one item, and a
bundle above the given limits. It shares `PortableNames` with the backup
planner. It does not open a file and does not know the destination.
`BundleExtractionPlanner.hasExactly` compares the entries of a written archive
with such a plan.

## Synthetic plugin fixtures

`PluginFixtureHarness.runPluginFixture` tests one plugin without reading a
machine. A fixture supplies portable relative path segments, file sizes, and
closed process states. The harness creates canonical synthetic observations,
then calls the same strict planner and candidate projector used by the engine.

The completed artifact contains the canonical manifest, authority plan,
discovery definition, candidate inventory, and one stable summary. The summary
counts portability classes and lists the evidence and terminal receipts that a
future real execution must produce.

Every summary has `executed: false`. The listed receipt requirements are a
checklist. They are not receipts, host evidence, approval, or permission to read
a file. A present required process returns a typed blocked result. Invalid
manifests, paths, sizes, effects, or observation relationships fail closed.

The TypeScript request, report, and artifact properties are read-only. The
nested candidate inventory keeps its existing contract type. JavaScript can
still forge or mutate structural objects. Consumers must compare the canonical
bytes and digest when identity matters. They must not treat any result shape as
proof that a host operation ran.

This harness is product-neutral. Game-specific fixture data and expected
inventory remain in each game package.

From the repository root, one command checks the schema, paths, fixture golden,
generated TypeScript, classic JavaScript, and cold/warm compiler output:

```bash
pnpm --filter @gamecarry/engine-hx test
```

`HostGrantBinder.bindDiscovery` freezes the definition and authority plan as one
execution input. A generic backup execution cannot add a discovery definition
later.

The engine can admit a strict tree record only with the exact observed receipt
from the same open discovery execution. That admission creates a one-use
in-memory lease.

Pure Haxe can consume the exact lease and project
`gamecarry.artifact-candidates@1`. The first projection supports `eachMatch`.
For `saves/*`, it creates one candidate for each directly selected entry, such
as `saves/world-a`. Descendants stay part of that candidate's cited observation.

The candidate is deterministic data, not host authority. It has no native path,
handle, capability, raw host error, file contents, or content digest. Its ID
cannot authorize a later file read.

The contract codec can independently recompute this data from the strict plan
and canonical observations. Persisted candidate JSON is accepted only when it
equals that result. This check proves the data relation, but it does not create
a live lease or authorize a new host operation.

`parentDirectory` and `singleArtifact` fail closed until focused fixtures prove
their exact grouping rules. Process evidence still grants no file access.
Therefore, this slice does not claim that a backup candidate is ready to read.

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

An observed receipt can support tree admission only while its exact
`BoundExecution` remains open. Copied receipt fields are insufficient. The
canonical tree digest must also equal the receipt evidence digest.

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
