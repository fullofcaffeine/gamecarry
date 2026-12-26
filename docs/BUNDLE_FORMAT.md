# Game Portable Bundle metadata

A Game Portable Bundle (`.gpb`) stores game data and the records that describe
that data. The bundle can contain exact source files and derived portable files.

The format keeps the exact source files because a derived file can lose data.
For example, a mobile import package can omit filesystem metadata.

## The smallest useful model

The writer creates the bundle in this order:

```text
raw and portable payload files
  -> creation receipt
  -> manifest
  -> manifest digest file
  -> close the archive
```

After the archive closes, another reader can produce more evidence:

```text
closed archive
  -> verification receipt
  -> publication attempt
  -> publication receipt
```

Each receipt states only what its producer can know at that time.

## What the manifest records

`gamecarry.bundle-manifest@2` records these facts:

- the source installation and platform;
- the plugin, plan, observation, and implementation digests;
- each source artifact and its logical source location;
- each raw payload file and its source-relative path;
- each derived portable projection and transform identity;
- compatibility choices for exact target profiles;
- intentional exclusions and warnings;
- the creation-receipt reference; and
- the payload file count and total byte count.

Logical source locations are not native filesystem paths. A later trusted
adapter binds a logical root to an approved native directory.

### Closed values and open references

Haxe types represent every closed value set. Platforms, outcomes, backup modes,
compatibility states, representation choices, and the digest algorithm use
closed enum abstracts.

Some identifiers belong to a plugin or catalog. Artifact kinds, projection
kinds, game IDs, and edition IDs are open references for this reason.

The decoder validates each open reference as a canonical identifier. A later
planner resolves that identifier against the reviewed plugin or catalog.

## Why the manifest uses major version 2

The old version-1 record was an incomplete prototype. It could list artifacts,
but it could not explain the relationship between raw and portable bytes.

The new fields change the meaning and shape of the record. Therefore, the new
contract uses major version 2 instead of reusing major version 1.

## Why the manifest does not contain its digest

A file cannot contain the digest of its final bytes without a dependency cycle.
The digest field changes the bytes that the digest must cover.

This design is invalid:

```text
manifest bytes include manifestDigest
manifestDigest = sha256(manifest bytes)
```

The version-2 format stores canonical manifest bytes in
`gamecarry/manifest.json`. It stores their digest in `gamecarry/manifest.sha256`
after the manifest bytes are final.

The digest file contains exact `sha256:<64 lowercase hex>` text without a
trailing newline.

The final archive digest also stays outside the open archive. A verification
receipt records that digest only after an independent reader closes and reads
the archive.

## Why there are three receipt types

The creation receipt is inside the bundle. The archive writer creates it before
the manifest and before the final archive exists.

The creation receipt can state that the writer emitted a specific file count and
byte count. It cannot state that the closed archive passed verification.

The verification receipt is separate from the bundle. It binds these values:

- the closed bundle digest;
- the manifest digest;
- the observed file count and byte count; and
- a `verified` or `invalid` result.

These are observed values. For an `invalid` result, the observed manifest digest
and payload totals can differ from the manifest. Issues explain that failure. A
`verified` result requires exact equality.

The publication receipt is also separate. It states whether a verified bundle
reached one named storage object. A failed or uncertain result must include an
issue.

`validateLifecycle` checks that these records form one chain. It recomputes the
creation, manifest, and verification receipt digests from canonical bytes.

It also checks the following facts:

- the manifest and creation receipt name the same bundle and plan;
- creation counts and verified verification counts match the manifest;
- verification did not finish before creation;
- publication refers to the exact verified receipt and digests; and
- publication did not finish before verification.

The dependency order is acyclic:

```text
creation receipt digest
  -> manifest digest
  -> verification receipt digest
  -> publication receipt
```

An isolated receipt decoder checks one record's shape. `validateLifecycle`
checks relationships between the supplied records.

Neither API observes an archive or provider. Neither API proves that a trusted
adapter issued the supplied evidence.

This separation prevents an upload result from becoming a false restore or
verification claim.

A failed portable projection records its limitations but contains no payload
entries. Compatibility data cannot select that projection for restore.

A raw compatibility choice also requires at least one raw payload entry. These
rules prevent a `compatible` label from naming bytes that do not exist.

## Archive path rules

Every payload path is relative and uses `/`. A path cannot contain these forms:

- an absolute path;
- `.` or `..` segments;
- an empty segment;
- a backslash or NUL value;
- a Windows device name or alternate-data-stream alias;
- a Windows-reserved character or a control character, also `DEL`;
- a non-NFC Unicode segment; or
- a segment that exceeds the UTF-8 or UTF-16 limit.

Raw paths start with `raw/<artifact-id>/`. Portable paths start with
`portable/<artifact-id>/`.

The codec rejects exact duplicate paths. On JavaScript, it also checks one
portable alias: Unicode NFC followed by ECMAScript `toLowerCase`.

This rule is not full Unicode case folding. A destination adapter must also
check the alias and normalization rules of its actual filesystem.

## Canonical bytes

The encoder sorts records whose order has no semantic meaning. It then emits one
closed JSON field order.

Byte counts use canonical unsigned 64-bit decimal strings. JavaScript cannot
represent every 64-bit integer as an exact `number`.

The encoder validates its typed input before it emits bytes. This second check
rejects a value if a caller mutates an array after decoding.

## What the codec proves

The codec proves the JSON shape, field vocabulary, paths, references, totals,
and canonical byte representation. It rejects an unknown major version before it
extracts contract fields.

It validates real UTC calendar dates and SemVer 2.0 identifiers. It does not
accept impossible dates or leading-zero numeric prerelease identifiers.

A fractional UTC timestamp uses its shortest exact form. It cannot end in zero.
Therefore, `.1Z` is canonical and the equivalent `.100Z` is rejected.

The codec does not prove that payload bytes match their digests. It also does
not prove that the archive closed, passed verification, or reached storage.

Native archive readers, writers, and storage adapters produce those
observations. Separate receipts preserve the difference between declared data
and observed results.

Read-only inspection is described in
[`BUNDLE_INSPECTION.md`](./BUNDLE_INSPECTION.md).

Streaming creation and its closed-partial boundary are described in
[`BUNDLE_CREATION.md`](./BUNDLE_CREATION.md).

Independent payload verification and durable receipt sidecars are described in
[`BUNDLE_VERIFICATION.md`](./BUNDLE_VERIFICATION.md).

Extraction into a new folder is described in
[`BUNDLE_EXTRACTION.md`](./BUNDLE_EXTRACTION.md).

The current executable codec runs through Genes on JavaScript. Its NFC path
check uses `String.prototype.normalize` through one narrow Haxe extern.

One audited `Dynamic` catch contains target-native JSON parser failures. No
`Dynamic` value enters trusted contract logic.

The Haxe record types contain no JavaScript or native-host values. Task
`gc-d5s.7.2` tracks a portable normalization boundary for future native Haxe
targets.

## Focused validation

Run the contract suite with the pinned repository toolchain:

```sh
pnpm --filter @gamecarry/contracts-hx test
```

The suite includes valid fixtures and rejected adversarial fixtures. It also
checks canonical reordering, digest stability, version changes, and mutation
after decoding.
