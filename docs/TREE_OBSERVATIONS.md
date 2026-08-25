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

The engine can now admit this record while the exact execution is still open.
Admission creates a one-use in-memory lease. Persisted JSON cannot recreate that
lease.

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

The decoded value is still a durable audit record only. A digest proves which
bytes the record contains. A digest does not prove who produced those bytes.

`HostGrantBinder.bindDiscovery` first freezes the definition and authority plan
as one execution input. A generic backup execution cannot admit discovery
evidence later.

`BoundExecution.admitTreeObservation` performs the live admission. It requires:

- the exact still-open execution;
- the exact receipt object produced by that execution;
- an `observed` receipt with no cancellation;
- the exact planned discovery frozen when the execution was bound;
- a strict tree-observation record for the same effect; and
- an observation digest equal to the receipt's evidence digest.

The receipt object check is important. Another object can copy every public
receipt field. It still does not have the identity stored by `BoundExecution`.

Admission returns `AdmittedTreeObservation`. This object is a request-local
lease. Its JSON form is only a safe summary. The summary cannot recreate the
lease or pass the exact object-identity check.

Close and cancellation revoke admission and projection. One enumerate effect can
admit one observation. One successful projection consumes each lease.

## Artifact candidates

`BoundExecution.projectArtifactCandidates` accepts one exact tree lease for each
discovery rule. It also accepts one process lease for each frozen process
condition. It returns `gamecarry.artifact-candidates@1` only when all conditions
are satisfied.

The first projection supports only `eachMatch`. For this rule:

```json
{
  "includes": ["saves/*"],
  "grouping": "eachMatch"
}
```

and these observed entries:

```text
saves/
saves/world-a/
saves/world-a/level.dat
```

the result contains one candidate rooted at `saves/world-a`. The nested file
does not become a second candidate.

The durable result has this shape. Digests are shortened in this example.

```json
{
  "formatVersion": "gamecarry.artifact-candidates@1",
  "plugin": { "id": "example.synthetic-game", "version": "0.1.0" },
  "platform": "windows",
  "installationId": "windows-release",
  "definitionDigest": "sha256:...",
  "authorityPlanDigest": "sha256:...",
  "executionId": "execution-1",
  "pathPolicy": "portableAsciiExact@1",
  "observations": [
    {
      "effectId": "enumerate:saves",
      "observationDigest": "sha256:..."
    }
  ],
  "processObservations": [
    {
      "effectId": "observe:synthetic-game",
      "observationDigest": "sha256:...",
      "identity": "synthetic-game",
      "state": "absent"
    }
  ],
  "candidates": [
    {
      "candidateId": "sha256:...",
      "ruleId": "saves",
      "effectId": "enumerate:saves",
      "rootId": "game-data",
      "observationDigest": "sha256:...",
      "selectionRoot": ["7361766573", "776f726c642d61"],
      "entryKind": "directory",
      "artifactKind": "save.world",
      "portability": "sameGameFamily",
      "sensitivity": "personal",
      "grouping": "eachMatch",
      "transforms": ["identity"]
    }
  ]
}
```

A candidate set records the exact `portableAsciiExact@1` path policy. Each
candidate contains the exact relative root bytes, entry kind, frozen rule
meaning, and observation digest. It contains no native path, file handle,
capability, raw host error, file content, or content digest.

The candidate ID is scoped to the definition, plan, execution, rule,
observation, relative root, and entry kind. It selects data inside this
candidate set. It does not authorize a later file read.

`ArtifactCandidateSetCodec.projectForPlannedExecution` is a pure verifier. It
revalidates each canonical tree and process observation. It then recomputes the
complete candidate set.

The strict decoder accepts persisted candidate JSON only when it equals that
result. Changing a root or evidence reference is not sufficient.

This pure recomputation does not recreate the live lease. It proves how the
candidate data follows from the cited records. It does not prove that those
records are fresh for a new host operation. A later read needs a new live
admission and a separate approved effect.

`parentDirectory` and `singleArtifact` fail closed. Their exact grouping rules
need separate fixtures before the engine can use them.

The Haxe API exposes only the plan-bound decoder. Generated JavaScript and
TypeScript visibility is not a security boundary, and their structural objects
can be forged. Every later authority boundary must copy and revalidate the
canonical bytes and the live execution relation.

## Still unsupported

This contract does not start the native helper. It does not add CSTR protocol
messages or a Node transport.

Process evidence uses its own strict contract and live lease. See
[Process observations](PROCESS_OBSERVATIONS.md).

Candidate projection now requires every frozen `processAbsent` condition. A
present process returns a normal blocked outcome instead of candidates.

Projection does not make evidence fresh for a later backup attempt. That later
attempt needs a new plan-bound admission.

Backup byte capture, final membership checks, archive creation, publication, and
restore are separate operations.

All current platform profiles remain `Unsupported`.

## Validation

The focused engine suite checks strict TypeScript and classic JavaScript. It
also checks cold and warm Haxe compiler-server output.

Adversarial cases cover field injection, binding substitution, malformed paths,
collisions, tree conflicts, matcher escape, limits, overflow, and caller-owned
array mutation. They also cover foreign receipts, digest substitution, closed
executions, cancellation, duplicate leases, missing leases, and replay.

Run the suite with:

```sh
pnpm --filter @gamecarry/engine-hx test
```
