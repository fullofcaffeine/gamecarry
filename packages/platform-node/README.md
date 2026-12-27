# Node platform adapters

`LocalFilesystemStore` is the privileged Node implementation of GameCarry's
provider-neutral storage port. A user-selected directory enters its private
constructor path through `LocalFilesystemStore.open`; the core receives only
logical `StorageObjectRef` values.

## Streaming rather than whole-file buffering

Writes accept one `tink.Chunk` at a time and handle partial OS writes before
resolving. Reads allocate at most the caller's requested chunk size, capped at 8
MiB. Neither session reads a complete bundle into memory.

`flush()` is available when a caller wants an explicit durability checkpoint. A
successful `close()` also syncs before closing, so a caller cannot make a
partial eligible for finalization while its writes are still only buffered by
the operating system.

If that sync fails, `close()` returns the problem and still releases the file
handle. The store then refuses to publish the partial, and `deletePartial` can
remove it.

## Why finalization uses a hard link

Checking that a final name is absent and then calling `rename` is unsafe on
POSIX filesystems: another process can create the name after the check, and
`rename` may silently replace it. The adapter instead:

```text
closed partial --link--> new final name --unlink--> remove partial name
```

Creating the hard link is one filesystem operation and fails with `EEXIST` if
the final name already exists. Readers either see no final object or the
complete closed file. If removing the old partial name fails after publication,
the operation still returns the valid final reference plus a typed cleanup
warning; it does not falsely claim that publication failed.

Final names are single logical filenames. The adapter rejects separators,
platform-reserved names, names that would exceed its portable byte budget, and
the private `.gamecarry-` namespace used for discoverable partials. This keeps
an authored final object from being mistaken for recovery state during a later
directory scan.

This is **atomic visibility**, not proof that the bytes are a valid GameCarry
bundle. The bundle engine must verify the closed partial before asking the
provider to publish it.

## Independent bundle verification

`NodeBundleVerificationReader` reopens one closed storage object. It hashes the
complete ZIP and streams every uncompressed entry with a 1 MiB chunk ceiling.

The reader reports facts only. `BundleVerifier` compares those facts with the
canonical manifest and constructs the typed verification receipt.

The reader can also report bounded byte deltas to the Haxe operation owner.
These facts contain `bundle-archive` or an archive entry path inside the trusted
engine boundary. Haxe replaces entry paths before it publishes progress.

The Node adapter does not assign operation sequence numbers, sample display
events, or create a terminal operation receipt. See
[`docs/OPERATION_EVENTS.md`](../../docs/OPERATION_EVENTS.md) for those owners.

`LocalBundleVerificationReceiptPublisher` stores that receipt in a
digest-addressed JSON sidecar. It syncs the storage directory after atomic
finalization. Then it rereads the exact final bytes before it reports success.

Atomic finalization controls visibility. The directory sync adds crash
durability for the final name on the supported local filesystems.

A payload mismatch produces a durable `invalid` receipt. An incomplete read,
cancellation, or sidecar error produces no verified result.

See [`docs/BUNDLE_VERIFICATION.md`](../../docs/BUNDLE_VERIFICATION.md) for the
complete authority flow, examples, and local trust limits.

The package runs the same provider-neutral conformance suite as the in-memory
adapter. Its separate Node tests cover facts that the shared contract must not
own, including reserved local filenames, portable filename limits, real file
contents, and rejection of symbolic links.

## Plugin containment is not implemented

`LocalFilesystemStore` manages complete bundle objects below one user-selected
storage directory. It does not recursively enumerate game data, resolve plugin
locators, or implement the plugin engine's read and write sessions.

`CurrentPlatformContainmentReports.nodeStorage()` records
`recursiveContainmentNotProven` for filesystem effects and
`processObservationNotProven` for process effects. Plugin binding therefore
returns `HostUnsupported` before it opens a session or calls the filesystem. A
later Node adapter must prove handle-relative traversal, link and alias
handling, limits, mutation races, process identity, and publication guarantees
before this report can change.

## Reading one user-selected folder

`SelectedFolderReader` reads one folder that the user explicitly selected. It is
the first step of the owner-only backup command, and it exists under the narrow
exception in
[ADR 0012](../../docs/decisions/0012-owner-only-selected-folder-read.md). It is
not plugin containment, and it does not change the report in the section above.

```text
SelectedFolderReader.read({selectedFolder, limits, cancellation})
  -> Success(SelectedFolderSnapshot) | Failure(SelectedFolderProblem)
```

`snapshot.observation()` is frozen data that is safe to store or show:

- `files`: `path`, `sizeBytes`, `sha256`, `contentUtf8`, and `textState`, in
  ordinal path order;
- `directories`: every directory below the selected folder, including empty
  ones; and
- `totalBytes`: the exact sum as decimal text.

Paths are relative to the selected folder and use `/`. A caller adds its own
logical prefix, such as `minecraftWorlds/NAME/`, before it gives the entries to
the Bedrock inventory. Text is returned only for `.json` files up to the text
limit. `textState` says why a text is absent.

The reader never follows a link and never writes. Reading can still cause the
operating system to update access times. For each file it observes the entry
with `lstat`, opens it with `O_NOFOLLOW` where Node has that flag, compares the
opened handle with the observation, hashes 1 MiB chunks, and compares again.
After all files, it repeats every directory listing and every observation. Any
difference is `changedDuringRead`. The reader does not return a partial result.

`snapshot.payloadSource(path, archivePath, cancellation)` returns a
`BundlePayloadSource` for one observed file. It accepts only an exact observed
`path`. When the bundle writer opens the source, the reader checks every parent
directory and the opened handle against the observation, and it checks the
handle again before it releases the last chunk. A difference is the existing
`sourceChanged` writer problem.

`snapshot.payloadSources(payloads, cancellation)` does the same for the complete
payload list of a backup plan. It returns no source if one path was not
observed.

This second stream is tied to the observation by file identity, size, and times
only. The reader does not hash the bytes again. `NodeBundleWriter` hashes the
streamed bytes and compares the SHA-256 with the planned digest. That comparison
is the byte proof.

A path below the selected folder can have at most 752 UTF-8 bytes. The Bedrock
inventory allows 1024 bytes for a whole path, and the `minecraftWorlds/NAME/`
prefix that a caller adds can use 272 of them. A longer path is `limitExceeded`
with the limit `pathBytes`.

The same tests run on macOS and on Windows in the hosted workflow. The Windows
run also uses real junctions and a real second program that locks a file. A
locked file gives `inUse`, with advice to close the game.

Every problem has a closed `kind`, a stable `code`, and a path relative to the
selected folder. A refused name is not echoed; the problem names its directory.

## Backing up one selected folder

`SelectedFolderBackup` connects the reader, `NodeBundleWriter`, the verifier,
the receipt publisher, and `LocalFilesystemStore`:

```haxe
SelectedFolderBackup.run(store, {
  snapshot: snapshot,
  plan: plan,
  compression: BundleCompression.Deflate,
  finalName: "my-world.gpb",
  verificationReceiptId: "verification-1",
  cancellation: cancellation
}).then(result -> switch result {
  case Success(backup): // backup.bundle and backup.evidence.receipt
  case Failure(problem): // problem.step, problem.code, problem.remains
});
```

The file gets its final name only after verification succeeds and the receipt is
durable.
[The complete backup](../../docs/BUNDLE_CREATION.md#the-complete-backup) gives
the order of the steps and what a stopped backup leaves on the disk.

## Extracting a bundle into a new folder

`BundleExtraction` verifies one bundle and writes its files into one folder that
did not exist before:

```haxe
BundleExtraction.run(store, {
  bundle: backup.bundle,
  parentFolder: selectedFolder,
  folderName: "My world copy",
  limits: BundleExtractionPlanner.defaultLimits(),
  verificationReceiptId: "verification-2",
  cancellation: BundleVerificationCancellationToken.create()
}).then(result -> switch result {
  case Success(extracted): // extracted.fileCount, extracted.exclusions
  case Failure(problem): // problem.step, problem.code, problem.remains
});
```

It is not a restore, and it has no rule about a game. `NewFolderWriter` is the
only code in this package that writes outside a storage folder. It works under
[ADR 0013](../../docs/decisions/0013-extract-into-a-new-folder.md).
[The extraction](../../docs/BUNDLE_EXTRACTION.md) gives the steps, what a
stopped extraction leaves on the disk, and which part refuses which threat.

## Writing the files of a bundle into one ZIP file

`BundleZipExport` verifies one bundle and writes its files into one new ZIP file
in a storage folder. It knows no game: the caller gives the plan with the name
of each entry. `planBedrockWorldFile` makes the plan for a `.mcworld` file.

The new file is a derived file, as in
[ADR 0004](../../docs/decisions/0004-raw-and-portable-payloads.md). The write
goes through the storage adapter, so it can never replace a file. The bundle
reader reads the closed file again before it gets its name. That read stops when
an entry has more bytes than the plan says.

The entries use DEFLATE, so a program that reads only from the front can read
the file too. They have one fixed time. Equal files give the same names,
contents, and order on each system. Only the same version of GameCarry and
Node.js gives the same bytes. A stopped export deletes its unfinished file.

## Opening a stored bundle

`PinnedOpen` is the one place that opens a stored bundle or a storage folder. It
checks the entry, opens it, and compares the opened object with the checked one.
It refuses links and junctions. Windows has no `O_NOFOLLOW`, so this comparison
is the protection there. A disk that gives no usable file number is refused.

Windows accepts a folder flush only on a handle with write access, and
`PinnedOpen` selects it. How much that flush protects after a power loss depends
on the filesystem and the disk.

`StorageObjectNames` is the one rule for a stored name. The part for a finished
file is `FinalFileName` in `packages/engine-hx`. It refuses names with a second
meaning on Windows, such as `bundle.gpb:notes`, `bundle.gpb.`, and `NUL.gpb`.

## Disabled contained-tree transport

`ContainedTreeHelperTransport` starts only the executable exported by
`@gamecarry/native-tree-helper`. Its public constructor has no executable,
argument, environment, working-directory, root, or path parameter. The small
JavaScript host resolves its own packaged binary and starts it with an empty
environment, private pipes, and no shell.

The host returns only `write`, `closeInput`, and `terminate`. It does not return
the child process, PID, executable path, stderr text, or another native handle.
Haxe validates complete protocol frames before a write and incrementally decodes
standard output. A malformed or partial frame permanently closes the transport.

Current tests prove three states:

1. The fixed helper sends one exact `Hello(0)` frame and exits after input
   closes.
2. A malformed local frame never reaches the helper.
3. Protocol input and client termination produce closed failure states, not
   evidence.

`ContainedTreeReadSession` now supplies the Haxe session semantics above this
transport. It owns the root handshake, one active effect, evidence validation,
closed outcome mapping, cancellation, and terminal settlement. Its focused tests
use a powerless fake transport, so they can exercise every legal helper result
without opening a native path.

No product factory constructs this session yet. The packaged helper still has no
root and rejects every operation. Therefore, this work does not change a
platform support report or give a plugin access to the filesystem.

Haxe `private` controls Haxe source access, but it is not a JavaScript security
boundary after generation. Downloaded plugins cannot execute JavaScript. The
trusted Node host is part of the trusted computing base. Before a real root is
added, the product factory must require a runtime-enforced one-shot grant that
ordinary JavaScript cannot create or reuse.

## Why there is one raw bigint expression

The pinned hxnodejs facade does not expose Node's bigint `statfs` overload. This
package declares the missing host shape locally and confines the multiplication
to:

```ts
(stats.bavail * stats.bsize).toString();
```

That preserves exact byte counts beyond JavaScript's safe integer range. It is a
product-local Node adapter, not a Genes compiler rule or an hxnodejs fork.
