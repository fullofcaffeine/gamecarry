# Streaming bundle creation

GameCarry can now create a closed `.gpb.partial` file without holding each game
file, or the complete archive, in memory.

This is the first creation step. It does not publish or independently verify a
backup. Those later steps need separate readers, decisions, and receipts.
[The complete backup](#the-complete-backup) connects the steps.

## The practical problem

A game world can contain files that are much larger than the available memory.
Reading one complete file before ZIP creation can stop the backup process.

The writer therefore requests at most 1 MiB from one payload source at a time.
It also pauses ZIP output while the destination stores the previous chunk.

For example, a 16 MiB source needs at least 16 source reads. The focused test
checks this behavior with generated zero bytes instead of a 16 MiB input file.

## The smallest useful model

```text
reviewed manifest and creation receipt
  -> pure Haxe writer plan
  -> logical payload sources
  -> streaming ZIP backend
  -> closed .gpb.partial candidate
  -> later independent verification
  -> later destination publication
```

A payload source is a narrow capability that returns bytes. It does not expose a
local path, file descriptor, provider URL, or credential to the writer plan.

A partial candidate is a closed archive that is ready for verification. It is
not a final backup and does not have a verification receipt.

## What Haxe owns

`BundleWriterPlanner` validates the manifest and creation receipt as one linked
lifecycle. It rejects mismatched identities, digests, payload totals, and plan
digests before a host effect starts.

The planner copies the admitted values. It then derives one payload list and
sorts that list by the portable archive path.

`BundlePayloadSource` and `BundlePayloadReader` form the portable streaming
boundary. A future filesystem, mobile, desktop, or native helper can implement
these interfaces without changing ZIP policy.

`BundleWriteCancellation` carries one live cancellation request. The Node
adapter checks it before each source read and after each destination write.

The Node adapter revalidates every supplied plan when `write` starts. This is
necessary because JavaScript does not preserve Haxe `private` and `final` as a
runtime authority boundary.

## What the Node backend owns

`NodeBundleWriter` uses the pinned `yazl` 3.3.1 library. This library supplies
ZIP framing, data descriptors, DEFLATE, and ZIP64 records.

The adapter opens each payload only when `yazl` requests that entry. It hashes
the bytes while they move through a Node `PassThrough` stream.

The adapter compares the observed byte count and SHA-256 digest with the
manifest. A mismatch stops the attempt and returns `bundle.write.sourceChanged`.

The adapter writes ZIP output through `StorageWriteSession`. It waits for each
destination write before it resumes ZIP output.

The first backend supports `store` and deterministic DEFLATE level 6. Every ZIP
entry uses the fixed date `1980-01-01T00:00:00Z` and regular-file mode `0644`.

The manifest remains the authority for source modification times and platform
metadata. ZIP header values are deterministic transport data only.

## Required archive order

The backend adds entries in this order:

1. Payload entries, sorted by archive path.
2. `gamecarry/receipts/backup.json`.
3. `gamecarry/manifest.json`.
4. `gamecarry/manifest.sha256`.

The creation receipt records the payload count and payload bytes. It cannot
refer to the later manifest bytes because those bytes do not exist yet.

The manifest refers to the canonical creation-receipt digest. The final digest
entry then refers to the canonical manifest bytes.

The backend never writes a second manifest and never changes an earlier entry.
It uses ZIP data descriptors, so it does not seek back into payload entries.

## Memory and size limits

Each source read is at most 1 MiB. A source that returns a larger chunk fails
the attempt.

The Node adapter copies each bounded chunk before it hashes or streams it.
Therefore, a source adapter cannot change archive bytes by reusing its buffer
after the read completes.

Each canonical manifest or creation receipt is at most 16 MiB in this backend.
These small semantic entries use a buffer because `yazl` requires one.

The Node backend accepts declared payload sizes up to JavaScript's exact integer
limit, `9,007,199,254,740,991` bytes. The portable manifest format has a larger
unsigned 64-bit range.

`yazl` keeps central-directory records for all entries until it closes the ZIP.
Memory is therefore bounded by source chunks, output chunks, semantic metadata,
and the number and path lengths of declared entries.

This task proves bounded memory for large payload files. It does not claim
constant memory for an unlimited number of archive entries.

## ZIP64 behavior

Small archives use ordinary ZIP records. `yazl` selects ZIP64 when an entry,
entry count, central-directory size, or central-directory offset needs it.

The candidate summary reports ZIP64 when these observed or declared limits
require it:

- at least 65,535 total ZIP entries;
- an archive output size greater than 4,294,967,294 bytes; or
- a payload entry larger than 4,294,967,294 bytes.

The read-only inspector independently recomputes the ZIP64 requirement from the
closed archive. The writer report is not accepted as verification evidence.

## Cancellation and cleanup

Cancellation stops new source reads and revokes the active source reader. The
writer never calls `StorageProvider.atomicFinalize`.

On success, the writer closes and flushes only the partial destination. The
caller then gives that partial object to the independent verifier.

On an error or cancellation, the result has no candidate. The caller must close
the destination session and call `StorageProvider.deletePartial`.

This explicit cleanup rule prevents an incomplete archive from receiving a final
`.gpb` name. `SelectedFolderBackup` applies the rule. See
[the complete backup](#the-complete-backup).

## The complete backup

`SelectedFolderBackup` in `packages/platform-node` connects the parts. It takes
the observation of one selected folder, its backup plan, and a local storage
folder. It adds no second writer, verifier, or path rule.

The steps run in this order:

1. **Prepare.** Check the plan, the sources, and the cancellation request. The
   plan must come from this exact observation of the folder, and its payload
   list must agree with its manifest. If not, a new file could be missing from
   the backup without a statement. Then create the partial file. A final name
   that exists stops the backup here.
2. **Write.** `NodeBundleWriter` copies each file and compares its size and
   digest with the plan.
3. **Verify.** `BundleVerifier` reads the closed partial file again. It gets the
   manifest digest that the writer reported. A bundle with another manifest is
   refused and gets no receipt.
4. **Publish the receipt.** The receipt becomes a durable file.
5. **Make visible.** The store gives the same file its final name, and never
   replaces a file. Then it syncs the folder.

Verification comes before the final name because people treat a `.gpb` file as a
backup. The final name is a second link to the verified file, so no byte is
copied after the check. A receipt contains the digest of the bundle and no file
name, so it stays correct when the name changes.

The caller gets a `VerifiedBackup` only after step 5. A stopped backup gives a
`BackupProblem` with the step, the cause, and what remains:

| Stopped in          | `remains`                            | Files in the storage folder                     |
| ------------------- | ------------------------------------ | ----------------------------------------------- |
| Prepare             | `Nothing`                            | No new file                                     |
| Write               | `Nothing`                            | The incomplete partial is deleted               |
| Write, delete fails | `IncompletePartial`                  | An incomplete partial                           |
| Verify, no result   | `UnverifiedPartial`                  | A closed partial, no receipt                    |
| Verify, refused     | `RefusedPartial`                     | A damaged partial and its `invalid` receipt     |
| Publish the receipt | `UnverifiedPartial`                  | A closed partial; a receipt file can also exist |
| Make visible        | `VerifiedPartial` or `VerifiedFinal` | The verified file and its receipt               |

`VerifiedFinal` means that only the last folder sync failed. The file has its
final name, but a power loss can still remove that name.

GameCarry deletes only the incomplete partial of its own attempt. It keeps a
closed file, also after a cancellation, and tells the caller its name. The
caller can delete it with `StorageProvider.deletePartial`.

Cancellation works until step 4 starts. After that only the name is missing, and
the backup finishes.

If the process stops without a result, the folder shows how far it came:

- Only a `.gamecarry-….partial` file: the file is not a backup. It can be
  incomplete, or closed and not verified.
- A partial and a receipt with the digest of that file: the receipt tells the
  result. If it says `verified`, only the final name is missing.
- A final name and a partial of the same file: the backup is good. The partial
  is a second name that can be deleted.

This operation makes the receipt durable before the final name exists. So it
does not leave a final name without a receipt. A partial never blocks a new
backup. GameCarry does not clean up or continue an old partial yet.

A change in the world after its file was copied does not stop the backup. The
bundle still contains exactly the state that the plan describes.

## What remains separate

The writer does not read a live game directory. `SelectedFolderReader` supplies
the payload sources for one folder that the user selected.

This change does not prove payload bytes by reading the closed archive. The
independent bundle verifier owns that work.

This change does not rename, upload, or publish the partial file. The storage
provider and publication workflow own that work after verification.

This change does not create a verification or publication receipt. The writer
returns only a closed-partial candidate summary.

## Local evidence

The focused engine test covers lifecycle validation, canonical ordering, owned
copies, and invalid receipt totals.

The Node test writes and inspects a real partial ZIP. It also covers changed
payload bytes, cancellation, partial cleanup, and a synthetic 16 MiB source.

Run the relevant package checks with the pinned repository toolchain:

```bash
pnpm --filter @gamecarry/contracts-hx test
pnpm --filter @gamecarry/engine-hx test
pnpm --filter @gamecarry/platform-node test
```

The repository acceptance gate remains:

```bash
pnpm ci:verify
```
