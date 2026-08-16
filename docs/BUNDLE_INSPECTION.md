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

The Node layer reports bounded central-directory facts and three small metadata
files. The Haxe layer validates those facts against the versioned bundle
contract. Neither layer treats the other layer's claim as proof.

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
- validates each raw entry name as UTF-8 before it creates a Haxe string.
- rejects the Info-ZIP Unicode Path override in both the central and local
  headers. One archive cannot give the same entry two names.
- compares each raw local-header name with its central-directory name.
- checks that local flags and compression match the central-directory values.
- validates that each entry's data stays inside the file.
- rejects numbers that JavaScript cannot represent exactly.
- reads only the creation receipt, manifest, and manifest digest.
- applies a 1 MiB receipt limit and a 4 MiB manifest limit.
- requires strict UTF-8 for those metadata bytes.
- closes the parser and descriptor on every terminal path.

It never joins an archive entry to a destination path. It never extracts data.

The reader also applies these memory limits before it retains an entry:

- at most 100,000 entries.
- at most 65,535 raw name bytes for one entry.
- at most 4,096 central or local extra-field bytes for one entry.
- no per-entry comment and no archive comment.
- at most 16 MiB for all retained central-directory metadata. This total
  includes the 46-byte fixed header, raw name, extra fields, and comment for
  each entry.

These limits bound retained parser metadata. They are separate from the 1 MiB
receipt limit and 4 MiB manifest limit.

The local adapter stops with a host error if Node does not provide `O_NOFOLLOW`.
This rule prevents the adapter from silently following a link on an unsupported
host. A later Windows adapter needs an equivalent pinned-file operation.

The adapter reports the size and local-header offset of each entry. It also
reports a candidate `zip64Required` value. The Haxe inspector recomputes that
value from the entry count, sizes, and offsets. It rejects a mismatch.

`zip64Required` means that an observed value reaches a reserved ZIP64 sentinel.
The first reserved values are 65,535 entries and 4,294,967,295 for a size or
offset field. It does not report which end-record form the writer selected when
all values stayed below those sentinels.

## What the Haxe inspector proves

The Haxe inspector validates and copies the native observation. It validates:

- the observation version and logical source identity.
- the reviewed entry-count and metadata-size limits.
- every canonical unsigned size and local-header offset.
- the native `zip64Required` value against its own recomputation.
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

The inspector returns one shared `inspected` projection for CLI and UI code. The
returned JavaScript object is frozen. Its public API contains only methods. It
has no exported class constructor and no public canonical-text or array backing
fields. Each method returns a primitive value or a detached copy.

TypeScript sees the method table as `Readonly`. A caller cannot replace a method
through the typed API. Caller changes to a returned manifest, receipt, path
array, or JSON value do not change later reads.

This shape prevents accidental mutation of a real inspector result. It does not
make a JavaScript object into authority. Code can manually create a similar
object. No GameCarry trust boundary accepts this projection as a receipt or as
verification evidence.

The summary reports `encrypted: false`. The inspector rejects the archive if any
entry uses ZIP encryption.

Invalid archive-controlled paths are not copied into error messages.

## What inspection does not prove

Inspection does not read or hash payload bytes. It does not compare payload
SHA-256 values. It does not create a verification receipt.

A successful result means that the archive structure and metadata agree. It does
not mean that the bundle is `verified`.

Independent post-close verification is described in
[`BUNDLE_VERIFICATION.md`](./BUNDLE_VERIFICATION.md). It streams every archive
entry and compares exact sizes and SHA-256 digests with the manifest.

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
The hostile fixtures also include an invalid raw UTF-8 name, a Unicode Path
override, more than 16 MiB of central metadata, a damaged local header, and a
central size that extends beyond the file.

The generated-TypeScript check rejects method replacement and use of
`BundleInspectionSummary` as a constructor. Haxe and JavaScript runtime checks
prove that the real result is frozen and that all returned structures are
detached.

Pure Haxe fixtures cover unsafe paths, duplicate paths, alias collisions,
unsupported entry kinds, encryption, unsupported compression, noncanonical
metadata, digest mismatches, and size mismatches.

The Node fixtures use `yazl` as a separate archive writer. Thus, the test does
not create its input with the reader implementation that it evaluates.
