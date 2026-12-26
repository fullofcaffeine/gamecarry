# Independent bundle verification

GameCarry verifies a bundle only after the ZIP archive is closed. The verifier
reopens that archive and reads every entry from the stored object.

This process answers one question:

> Do the closed archive bytes match the canonical manifest?

The answer is stored in a separate receipt. The verifier never edits the
immutable bundle.

## Why inspection is not sufficient

Read-only inspection checks archive structure and the three metadata entries. It
does not read a world file or compare a payload digest.

For example, a manifest can declare this payload:

```json
{
  "archivePath": "raw/world-1/level.dat",
  "sizeBytes": "4",
  "sha256": "sha256:..."
}
```

The ZIP entry can still contain different four-byte data. Its structure and
declared size can remain valid.

Independent verification reads those four bytes. It calculates their SHA-256
digest and compares the result with the manifest.

## The complete local flow

```text
closed .gpb partial
  -> strict metadata inspection
  -> complete ZIP-byte digest
  -> streamed digest and size for every entry
  -> Haxe comparison with the canonical manifest
  -> host-observed completion time
  -> canonical verification receipt
  -> atomic receipt sidecar publication
  -> storage-directory sync
  -> exact receipt read-back
  -> verified or invalid result
```

Each stage has one authority. A later stage does not change the meaning of an
earlier result.

### 1. The Node reader reports facts

`NodeBundleVerificationReader` uses the existing strict metadata reader first.
It then opens the logical storage object with `PinnedOpen`, which refuses links
on every system.

The reader keeps the second file descriptor open for the complete data pass. It
calculates the digest of the raw ZIP bytes with positional 1 MiB reads.

The reader also validates raw central and local ZIP names. It rejects alternate
Unicode names, links, encryption, unsupported compression, and malformed extra
fields.

Then it streams every uncompressed entry through SHA-256. It retains only one
bounded chunk and one digest state for the active entry.

The reader reports paths, sizes, digests, and the complete bundle digest. It
does not decide whether the bundle is valid.

### 2. Haxe decides the result

`BundleVerifier` copies the complete native observation before it uses it. It
then applies the same strict archive and manifest contracts as inspection.

The verifier creates an expectation for each item:

- each raw payload.
- each successful portable projection.
- the creation receipt.
- the canonical manifest.
- the manifest digest file.

The verifier compares the exact entry set, order, size, and SHA-256 digest. A
payload mismatch produces an `invalid` receipt with a stable issue code.

A caller that knows the bundle can give its `expectedManifestDigest`. If the
file contains another manifest, verification stops with `unexpectedBundle` and
publishes no receipt. A receipt alone says only that a file agrees with its own
manifest.

A verified receipt binds the following values:

- the bundle ID.
- the digest of the complete closed ZIP.
- the manifest digest observed during the second pass.
- the observed payload count and byte count.
- the caller-owned receipt ID.
- the completion time from the trusted host clock.

For an `invalid` result, the count includes every observed non-metadata entry.
An extra file therefore increases the count and byte total. A changed manifest
entry records its observed digest instead of the expected digest.

The verifier rejects an observed payload total that exceeds an unsigned 64-bit
value. This malformed native value cannot become a receipt.

The receipt codec validates the complete creation-to-verification lifecycle. The
native reader cannot create this receipt.

The shared operation owner can publish sampled progress while this work runs. It
creates a separate terminal operation receipt after verification settles. See
[`OPERATION_EVENTS.md`](./OPERATION_EVENTS.md) for these application events.

### 3. The local publisher stores the receipt

`LocalBundleVerificationReceiptPublisher` creates a digest-addressed JSON
sidecar. The filename uses the receipt digest, not a native source path.

The publisher writes a closed partial and flushes it. Then the local storage
adapter creates the final object atomically.

The publisher syncs the storage directory after it creates the final name. This
step asks the system to make the directory entry durable. On Windows, how much
this protects after a power loss depends on the filesystem and the disk.

The publisher then reopens the final sidecar. It compares every byte with the
canonical receipt. A matching existing sidecar is an idempotent success.

Two concurrent publishers can create separate partial files. One final link
wins. The other publisher removes its partial and adopts the winner only when
the winner contains the exact same bytes.

The public result exists only after this read-back succeeds. Therefore, an
in-memory receipt candidate cannot become durable `verified` state.

## What `verified` means

`verified` means that the observed closed ZIP bytes match the canonical
manifest. It also means that the local publisher durably stored the exact
receipt sidecar.

This result proves data integrity for one bundle digest. It does not prove any
of these facts:

- who created or signed the bundle.
- whether the files are safe or useful.
- whether a restore is compatible with a target installation.
- whether the bundle reached a remote provider.
- whether the current object name still contains the same bytes later.

A signature can provide publisher authenticity later. Restore planning and
publication receipts own the other claims.

## Failure and cancellation behavior

Malformed native facts stop before receipt publication. Host errors contain no
native path or raw operating-system message.

A completed payload mismatch is different. The verifier publishes an `invalid`
receipt because that negative result is useful durable evidence.

During the second pass, cancellation stops the active bounded read. The verifier
does not publish a receipt for an incomplete observation.

The first strict metadata inspection does not accept a cancellation token. The
verifier checks cancellation before and after that bounded pass. Later ZIP,
header, payload, and final identity reads check the token while they run.

The reader compares the file device, inode, size, modification time, and change
time before and after its data pass. A change produces `archiveChanged`.

## Local trust limits

The local adapter trusts the user-granted storage root after `open()`. It does
not pin that root with a native directory handle.

The selected bundle leaf uses `PinnedOpen` and keeps its descriptor. Code with
the same user identity can still attack the trusted storage directory itself.

The second data pass validates and hashes all semantic entry bytes. If the
pathname selects another equivalent archive, the receipt binds that second
archive's complete digest.

An administrator can bypass ordinary same-user filesystem controls. The local
receipt is integrity evidence, not a defense against a hostile administrator.

Cloud and mobile providers can implement the same Haxe ports. Each adapter must
provide equivalent immutable-object and receipt-commit evidence.

## Reading the entries for an extraction

`NodeBundleVerificationReader.readEntries` is the same second pass for an
extraction. It gives the digest of the opened file and then each chunk to a
receiver, and it waits for the receiver after each chunk. See
[the extraction](./BUNDLE_EXTRACTION.md).

## Trusted composition and public projections

The receipt publisher is a trusted host capability. The local production
composition supplies the sidecar publisher and its directory-sync operation. A
caller-provided fake publisher does not prove durable storage.

The returned summary is a frozen method table. Its methods return detached
values, and the generated module exports no summary class constructor.

TypeScript uses structural types. A caller can create another object with the
same method names. Therefore, a summary-shaped object is not independent
evidence.

An authority boundary must use the canonical receipt bytes, receipt digest,
logical source evidence, and a trusted publisher. A UI or CLI must not accept a
summary-shaped object as proof by itself.

## Focused validation

Use the pinned Node and pnpm versions for these commands:

```sh
pnpm --filter @gamecarry/engine-hx test
pnpm --filter @gamecarry/platform-node test
```

The pure Haxe fixtures cover exact success, observed totals and digests,
malformed native facts, request ownership, the post-read clock, cancellation,
and mutation during publication.

The Node fixtures verify a real writer-produced ZIP and its complete digest.
They also sync, publish, and reread a real receipt sidecar.

Additional fixtures cover concurrent publication, a wrong existing sidecar,
directory-sync failure, pathname replacement, same-inode mutation, and
cancellation between each later read phase.

A separate real ZIP contains valid structure and incorrect payload bytes. It
must produce `invalid`, never `verified`.

The 16 MiB synthetic fixture completes with the 1 MiB read ceiling. A second
attempt cancels after several active raw-hash pulls and publishes no receipt.
