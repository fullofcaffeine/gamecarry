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

Neither object contains the resolved user directory. A future binder resolves
the known-folder request after approval. It keeps the result in private memory
for one execution attempt.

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

The later execution layer will add a new execution ID for each attempt. It will
bind the approved plan digest, private sessions, effect receipts, and final
outcome. Reusing a plan does not reuse a live grant.
