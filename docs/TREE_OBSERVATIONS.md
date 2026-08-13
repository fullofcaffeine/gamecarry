# Canonical tree observations

## Why this contract exists

A plugin manifest describes files that GameCarry may need. An authority plan
describes the exact read-only operation that a host may attempt.

Neither value proves that a file exists.

`gamecarry.tree-observation@1` records one claimed-complete result from one
planned tree enumeration. It binds the record to these exact values:

- plugin version;
- platform;
- discovery-definition digest;
- authority-plan digest;
- execution ID;
- requirement ID;
- effect ID; and
- logical root ID.

A structurally valid observation is a durable audit record. The format alone
does not prove that a live helper saw every entry. It is not a file capability,
backup, content hash, archive, receipt, or verification.

## Example

The path segments use lowercase hexadecimal text. Each pair of digits is one
exact byte. Segment boundaries stay explicit.

```json
{
  "formatVersion": "gamecarry.tree-observation@1",
  "plugin": {
    "id": "example.synthetic-game",
    "version": "0.1.0"
  },
  "platform": "windows",
  "definitionDigest": "sha256:...",
  "authorityPlanDigest": "sha256:...",
  "executionId": "execution-1",
  "requirementId": "read:game-data",
  "effectId": "enumerate:saves",
  "rootId": "game-data",
  "pathPolicy": "portableAsciiExact@1",
  "completion": "complete",
  "entries": [
    {
      "kind": "directory",
      "pathSegments": ["7361766573"]
    },
    {
      "kind": "regularFile",
      "pathSegments": ["7361766573", "776f726c642d61"],
      "sizeBytes": "4"
    }
  ],
  "entryCount": 2,
  "totalFileBytes": "4"
}
```

The first path segment is the exact UTF-8 byte sequence for `saves`. The codec
does not store an absolute path or a platform separator.

## Complete-tree rules

The first format admits only directories and regular files. It has no variant
for links, sockets, devices, or other special files.

Each nested entry must follow its parent directory. A regular file cannot be an
ancestor. Entries must use exact unsigned byte order, segment by segment.

The declared entry count must equal the entry array. The declared byte total
must equal all regular-file sizes. Addition must fit in an unsigned 64-bit
integer.

Every entry must fit the approved effect limits. It must also fit the exact
include rules and avoid every exclusion rule.

The codec rejects duplicate entries, collisions, bad ordering, count and size
inconsistency, and limit errors. It cannot detect a producer that omits an entry
and also changes the declared count and total. Version 1 has no partial
observation value.

## Portable path policy

`portableAsciiExact@1` first validates each hexadecimal value as exact UTF-8. It
then admits only portable ASCII bytes.

The policy rejects these values:

- empty, `.` or `..` segments;
- forward or backward separators inside a segment;
- control bytes;
- Windows reserved characters and device names;
- trailing dots or spaces;
- more than 255 bytes in one segment;
- more than 128 segments in one path;
- malformed UTF-8; and
- every non-ASCII name.

The ASCII limit is deliberate. It avoids dependence on a host or JavaScript
runtime's Unicode normalization and case-fold tables. It also rejects uncertain
Unicode names instead of changing their bytes.

This policy is sufficient for the first synthetic fixture. It is not a claim
that all real game directories use ASCII. A later policy needs a pinned Unicode
table and cross-language fixtures before GameCarry can admit those names.

## Decoder and authority boundary

Call `TreeObservationCodec.decodeForPlannedExecution`. Pass the expected
execution ID with the complete planned discovery. The function first copies and
revalidates the plan through its strict codecs. It then requires the record to
name that exact execution.

It then parses the observation through `genes.ts.Unknown`. Unknown fields,
versions, references, kinds, paths, and counts fail with a stable code and JSON
path.

The returned digest identifies the canonical observation bytes. The digest does
not grant access to the logical root.

The value is a durable audit record only. A later engine slice must add a live,
one-use freshness lease from the same execution. That admission step must prove
that the helper completed the enumeration. Persisted JSON cannot recreate the
lease.

The Haxe API exposes only the plan-bound decoder. Generated JavaScript and
TypeScript visibility is not a security boundary, and their structural objects
can be forged. Every later authority boundary must copy and revalidate the
canonical bytes and the live execution relation.

## Still unsupported

This contract does not start the native helper. It does not add CSTR protocol
messages or a Node transport. It does not group entries into artifacts.

Process evidence is a separate contract. Backup byte capture, final membership
checks, archive creation, publication, and restore are also separate operations.

All current platform profiles remain `Unsupported`.

## Validation

The focused engine suite checks strict TypeScript and classic JavaScript. It
also checks cold and warm Haxe compiler-server output.

Adversarial cases cover field injection, binding substitution, malformed paths,
collisions, tree conflicts, matcher escape, limits, overflow, and caller-owned
array mutation.

Run the suite with:

```sh
pnpm --filter @gamecarry/engine-hx test
```
