# Read-only bundle inspection

GameCarry can inspect a `.gpb` file before it extracts or restores any data.
Inspection answers one limited question:

> What does this archive declare that it contains?

Inspection does not prove that the payload bytes are correct.

## Why this boundary exists

A ZIP parser reads untrusted archive structure. A malformed archive can report
unsafe names, duplicate entries, extreme sizes, links, or unsupported methods.

The Haxe core must not trust a parser result automatically. It must also not
receive a native path or file descriptor.

The implementation therefore has two layers:

```text
Node ZIP reader
  -> bounded archive observation
  -> Haxe inspector
  -> read-only summary
```

The Node layer reports central-directory facts and three small metadata files.
The Haxe layer validates those facts against the versioned bundle contract.

## What the Node reader does

The first Node adapter uses
[`yauzl` 3.4.0](https://github.com/thejoshwolfe/yauzl). This library supports
ZIP64 and lazy central-directory reads. It also validates declared sizes while
it reads an entry.

GameCarry uses it as a replaceable parsing backend. The library does not decide
whether a `.gpb` file is valid.

The adapter:

- opens one final local object with `O_NOFOLLOW`.
- keeps that file descriptor open for the complete read.
- reads central-directory entries one at a time.
- reads each local header and validates that its data stays inside the file.
- rejects numbers that JavaScript cannot represent exactly.
- reads only the creation receipt, manifest, and manifest digest.
- applies a 1 MiB receipt limit and a 4 MiB manifest limit.
- requires strict UTF-8 for those metadata bytes.
- closes the parser and descriptor on every terminal path.

It never joins an archive entry to a destination path. It never extracts data.

The local adapter stops with a host error if Node does not provide `O_NOFOLLOW`.
This rule prevents the adapter from silently following a link on an unsupported
host. A later Windows adapter needs an equivalent pinned-file operation.

The adapter reports `zip64Required` only when observed sizes, offsets, or entry
counts exceed classic ZIP limits. It does not claim which end-record form the
writer selected when classic ZIP limits were sufficient.

## What the Haxe inspector proves

The Haxe inspector validates and copies the native observation. It validates:

- the observation version and logical source identity.
- the reviewed entry-count and metadata-size limits.
- portable archive paths and lowercase aliases.
- exact duplicates and portable alias collisions.
- regular files only, with no links or directory entries.
- explicit UTF-8 names and no ZIP encryption.
- only `STORE` or `DEFLATE` compression.
- canonical manifest and creation-receipt JSON.
- the exact `manifest.sha256` text.
- the manifest-to-creation-receipt lifecycle link.
- the exact declared payload entry set.
- canonical entry order.
- each declared uncompressed size.

`gamecarry/manifest.sha256` contains the exact `sha256:<64 lowercase hex>` text.
It has no trailing newline.

The inspector returns one shared `inspected` summary for CLI and UI projections.
Each projection is a detached copy. Caller changes cannot alter the result or
make its manifest disagree with its digest.

The summary reports `encrypted: false`. The inspector rejects the archive if any
entry uses ZIP encryption.

Invalid archive-controlled paths are not copied into error messages.

## What inspection does not prove

Inspection does not read or hash payload bytes. It does not compare payload
SHA-256 values. It does not create a verification receipt.

A successful result means that the archive structure and metadata agree. It does
not mean that the bundle is `verified`.

Task `GC-BND.5` will add an independent post-close verifier. That verifier must
stream every declared payload and reject missing, extra, truncated, or modified
bytes.

The first adapter uses the local store's current root-binding contract. It pins
the selected file, but it does not add a new directory-handle containment claim.
Stronger provider and mobile adapters can implement the same Haxe reader port
without changing inspection semantics.

## Validation

Run these focused checks with the pinned repository toolchain:

```sh
pnpm --filter @gamecarry/contracts-hx test
pnpm --filter @gamecarry/engine-hx test
pnpm --filter @gamecarry/platform-node test
```

The fixtures include classic ZIP and ZIP64 archives. A symbolic-link object, an
extra entry, an archive comment, and malformed bytes exercise the Node adapter.
A damaged local header proves that central metadata alone cannot make an archive
valid.

Pure Haxe fixtures cover unsafe paths, duplicate paths, alias collisions,
unsupported entry kinds, encryption, unsupported compression, noncanonical
metadata, digest mismatches, and size mismatches.

The Node fixtures use `yazl` as a separate archive writer. Thus, the test does
not create its input with the reader implementation that it evaluates.
