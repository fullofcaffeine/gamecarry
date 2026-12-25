# Minecraft Bedrock discovery and inventory

This package owns GameCarry's rules for locating a current Minecraft Bedrock
installation on Windows. The rules are game-specific, so they do not belong in
the generic plugin engine or in Cafetera.

## What it does

The package creates one read-only discovery plan. The plan asks the trusted host
to resolve Windows' `roamingAppData` known folder and bind below its
`Minecraft Bedrock` child. It then observes only this bounded family:

```text
users/**
```

The expected current root has this relative shape:

```text
Minecraft Bedrock/users/<profile>/games/com.mojang
```

`<profile>` can be `shared` or another user directory. GameCarry does not assume
that `shared` is the only valid suffix.

The plan does not contain `%APPDATA%`, a drive letter, a username, or an
absolute path. Windows can relocate the roaming profile, and the host resolves
that location at run time. The durable plan remains unchanged.

## What each result means

- `Located` means one exact directory matched the documented current shape.
- `Missing` means a complete observation contained no candidate.
- `Relocated` means a `com.mojang` directory was visible, but it had a different
  shape. GameCarry reports it and does not guess.
- `Ambiguous` means more than one possible root was visible.
- `Inaccessible` means the host could not read the bounded subtree.
- `Uncertain` means the host cannot prove that its read completed.
- `Rejected` means the canonical observation did not match the exact plan or
  contract.

Candidate IDs are hashes of relative path evidence. They are not paths and do
not grant filesystem access.

## How artifact inventory works

Discovery answers one question: where is the supported `com.mojang` tree?
Inventory answers a different question: which observed files have product
meaning inside that tree?

For example, `minecraftWorlds/my-world/level.dat` can belong to a world.
`logs/latest.log` does not belong to a backup. An unfamiliar root is not safe
only because it exists next to a world.

The inventory classifier receives bounded logical paths and byte counts from a
validated observation. It does not receive an absolute path or a file handle. It
returns three lists:

- `inventory` contains every recognized artifact candidate and its status.
  Membership alone does not mean the artifact is safe to back up. Partial,
  malformed, and ambiguous candidates stay visible for review.
- `excluded` contains known unsafe or temporary file classes, with a reason.
- `unknown` contains unfamiliar roots that require a later product decision.

Every artifact retains the exact logical paths and byte count that support its
classification. Pack artifacts also retain a UUID and version from a valid
manifest. Duplicate identities become `ambiguousIdentity`. The classifier does
not select one duplicate.

Worlds without both `level.dat` and database evidence become `partial`.
Malformed manifests become `malformed`. Skin packs remain `reviewRequired`
because their portability and entitlement need a separate policy decision.

The classifier recognizes the reviewed development-pack roots. It does not
enable them by a wildcard. Caches, logs, lock files, credential-shaped files,
and protected account content stay outside the inventory.

One file looks like a log but is world data. LevelDB, the world database, keeps
its newest writes in `db/<number>.log`. The inventory keeps that file with the
world, because a backup without it loses recent progress.

The synthetic corpus is the independent expected result. It contains invented
world and pack records, exclusions, Unicode names, malformed cases, and
duplicate identities. Both generated TypeScript and classic JavaScript must
produce the same decisions from that corpus.

Inventory is still not backup permission. A later approved operation must bind
fresh native evidence before it reads payload bytes or writes a bundle.

## How world coherence works

A Bedrock world can contain behavior packs and resource packs. The world also
has JSON files that name the packs it needs.

The coherence analyzer reads these files:

- `world_behavior_packs.json`;
- `world_resource_packs.json`; and
- the `dependencies` array in each nested pack manifest.

Each pack reference contains a UUID and a version. The analyzer keeps that
reference, its source file, and its original array position.

The analyzer then creates one group for each complete world. The group owns the
world and only the packs that are inside that world directory.

For example:

```text
minecraftWorlds/example/
├── level.dat
├── db/...
├── behavior_packs/local-behavior/manifest.json
└── resource_packs/local-resource/manifest.json
```

This layout produces one group with three members. Every logical source path has
one member owner.

A world can reference a pack in a global pack directory. The analyzer records
that external link, but it does not add the global pack to the world group.
Thus, two worlds cannot claim the same global source bytes.

The group becomes `reviewRequired` in these cases:

- dependency metadata is malformed;
- a dependency is missing;
- two packs match one dependency;
- a dependency exists only outside the world;
- the world does not use a nested pack, directly or through another pack;
- a member did not pass inventory classification; or
- the inventory excluded a file inside the world, other than its own
  `world.lock`.

An excluded file has no owner in the group. The `contentExcluded` warning gives
its path, so the world does not look complete without it. A pack that only names
itself does not count as used.

`reviewRequired` is not a backup or portability claim. It means that the graph
needs a later product decision.

The graph is pure data. It has no file handle, native path, read permission, or
write permission. TypeScript receives readonly types, but a caller can forge a
similar structural object. A trusted operation must use validated evidence and
its own authority contract.

This slice does not create a backup plan or archive. It gives a later planner
one owner for each grouped source path. That planner must still bind fresh host
evidence and approved effects.

Script-runtime dependencies, such as `@minecraft/server`, do not name local pack
files. The analyzer validates their basic metadata shape, but it does not turn
them into local pack edges.

The parser follows Microsoft's documented UUID, version, and pack-format shapes
for
[world pack lists](https://learn.microsoft.com/en-us/minecraft/creator/documents/createaworldtemplate?view=minecraft-bedrock-stable)
and
[pack manifest dependencies](https://learn.microsoft.com/en-us/minecraft/creator/reference/content/addonsreference/packmanifest?view=minecraft-bedrock-stable).
It accepts manifest version 1 for skin packs and version 2 for behavior and
resource packs. Manifest version 3 remains outside this slice.

## Why this does not scan a real machine yet

The package only creates a plan and interprets canonical evidence. It has no
Node, Electron, Rust, Windows, or filesystem API.

Live tree access stays disabled until `gc-d5s.2.3` proves native
descriptor-relative containment. We do not add a temporary path-based scanner.
Tests use virtual directory facts and need neither Windows nor Minecraft.

The generic host adapter will eventually run this plan. The product package will
continue to own only the Minecraft path shape and the meaning of the result. It
will not receive native paths, file descriptors, or ambient filesystem access.

This split lets us test the Minecraft rule now without weakening the host
security boundary. A later trusted adapter can execute the same plan after it
receives an approved one-shot capability.
