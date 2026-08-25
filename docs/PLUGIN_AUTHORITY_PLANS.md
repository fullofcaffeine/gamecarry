# Plugin authority plans

A plugin manifest describes game data. It does not give a plugin access to the
computer. A host effect needs a separate version-2 authority plan.

This separation prevents a dangerous shortcut. A string such as `roamingAppData`
is a request for one reviewed host fact. It is not a directory path, a
filesystem handle, or permission to read files.

## The three stages

1. The planner creates a deterministic plan with logical requirements and exact
   effects.
2. The user or policy approves the plan digest.
3. Trusted host code binds each requirement to a private, request-local session.
   The executor receives only an effect ID.

For example, a backup plan can contain this request:

```json
{
  "id": "read-game-data",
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

The plan can then refer to that requirement from one exact effect:

```json
{
  "effectId": "enumerate-worlds",
  "kind": "enumerateTree",
  "requirementId": "read-game-data",
  "rootId": "game-data",
  "includes": ["worlds/**"],
  "excludes": ["worlds/cache/*"],
  "limits": {
    "maxDepth": 12,
    "maxEntries": 1000,
    "maxFileBytes": "1048576",
    "maxTotalBytes": "10485760"
  }
}
```

Neither object contains the resolved user directory. `HostGrantBinder` resolves
the known-folder request after exact approval. It keeps the result in private
memory for one execution attempt.

An approved plan is still not host evidence. An enumerate-tree effect can
produce a strict `gamecarry.tree-observation@1` audit record. The record binds
the exact plan, execution, requirement, effect, and logical root.

The record claims complete directory membership and regular-file sizes. Live
admission must prove that completion claim. The record contains no native path
and no file-content claim. See
[the tree-observation guide](TREE_OBSERVATIONS.md).

The binder first encodes and decodes the supplied typed plan. This step creates
a strict snapshot, so later changes to the caller's arrays cannot change the
execution. Trusted policy receives the exact plan digest, requirement IDs, and
effect IDs before any session opens.

If policy approves the request, the host opens a capability-specific session for
each requirement. Session binding is asynchronous and ordered. The binder does
not return an execution until every session reports that it is ready.

If a later session rejects the request, the binder closes every earlier session.
A read session can only enumerate or read the frozen effects. A write session
can only publish the frozen effect. A process session can only observe the
frozen process identity. The public execution API does not accept paths,
commands, sessions, or replacement effect data.

## What the plan can contain

The current backup plan supports these effect types:

- enumerate one contained tree;
- read one exact contained file; and
- observe one reviewed process identity.

The current restore plan supports one exact publication effect. It names a
logical target and an artifact ID. It does not contain artifact bytes or a
native destination path.

The following values are closed and typed:

- platform names;
- known-folder and process catalog IDs;
- containment requirements;
- built-in features;
- effect types;
- publication requirements; and
- conflict policies.

Environment and package locator variants exist for later reviewed catalogs.
Their catalogs are empty now, so the decoder rejects all such IDs.

## Exact version and fields

Operational plans use exact schema versions:

- `gamecarry.backup-plan@2`;
- `gamecarry.restore-plan@2`.

The decoder rejects a later minor version. It also rejects every unknown field.
This differs from historical storage contracts that can preserve non-operational
forward-minor data. An older executor must not guess what a new authority field
means.

The decoder also checks these relationships:

- each requirement ID and effect ID is unique;
- each effect refers to an existing requirement of the correct type;
- filesystem effects use the same logical root as their requirement;
- process effects use the same reviewed process identity;
- every requirement authorizes at least one exact effect; and
- no effect can add authority that its requirement did not request.

## Path and glob rules

Paths contain only segments below one logical root. The decoder rejects absolute
paths, backslashes, empty segments, `.` and `..`, NUL bytes, Windows device
aliases, alternate data-stream syntax, and trailing dot or space aliases.

Each literal segment must contain valid Unicode scalar values in NFC form. The
decoder preserves exact case. It does not fold uppercase and lowercase names.

The contract also has these fixed admission limits:

- 255 UTF-8 bytes in one literal segment;
- 255 UTF-16 code units in one literal segment;
- 128 segments in one path or glob;
- 256 include patterns;
- 256 exclude patterns; and
- 4,096 total include and exclude segments in one enumeration effect.

The native adapter must apply the same Unicode and length rules to stored names.
It must reject normalization collisions and wrong-case matches.

Globs use a small grammar:

- a literal segment, such as `worlds`;
- `*` as one complete segment; and
- `**` only as the final complete segment.

Every glob starts with a literal directory. Patterns such as `**`, `*.dat`, or
`worlds/**/current` are rejected.

These text checks do not prove native filesystem containment. The first host
implementation must report `Unsupported` until a platform profile can provide
the requested containment guarantee. A later native helper will use
handle-relative traversal and platform-specific alias checks.

## Current platform reports

The engine records three explicit fail-closed reports. Report version 2 uses a
closed state for each capability:

```text
Unsupported(reason)
Supported(profileId)
```

The profile ID names one exact operating system and filesystem guarantee. It
does not mean that all hosts on that operating system are supported.

The current reports are:

- Node storage handles complete bundle objects in one selected directory. It
  does not recursively execute plugin rules.
- The Electron renderer is presentation-only and receives no plugin session.
- Expo admits one selected document. It does not grant a directory tree.

All filesystem and process requirements return `HostUnsupported` on these
boundaries. The unsupported factory has no native host dependency and cannot
create a session. A shared conformance suite checks every requirement kind and
also sends backup and restore plans through `HostGrantBinder`.

Changing a report to supported requires a real platform adapter and its native
containment proof. A path-only implementation is not sufficient.

## Type boundary

JSON enters the codec as `genes.ts.Unknown`. Each value is checked before it
becomes a plan type. The only `Dynamic` value is the target-native exception
that Haxe's JSON parser can throw. It is caught at the JSON boundary and never
enters plan logic.

The open `PluginExtensions` record remains non-operational metadata. Extension
values cannot become requirements, effects, catalog IDs, or execution input.

## Digest is identity, not permission

The codec produces a SHA-256 digest from its deterministic plan encoding. The
digest identifies the plan that was reviewed. It does not grant authority.

The execution layer adds a new execution ID for each attempt. It binds the
approved plan digest, private sessions, and effect receipts. Reusing a plan does
not reuse a live grant.

An effect ID is only a label inside one bound execution. A label from another
execution cannot carry another payload or session. If both executions use the
same label, each one still runs only its own frozen effect. A completed effect
cannot run again.

Cancellation does not imply rollback or success. A running session receives a
cancellation request. If cancellation arrives before receipt settlement, a later
observed host result becomes `uncertain` and loses its evidence digest.

If the effect settles first, its observed receipt remains valid. A later
cancellation cannot change that finished receipt.

JSON inspection of a bound execution includes only its execution ID and plan
digest. It excludes plans and sessions, and no API can use that record to
recreate an execution.
