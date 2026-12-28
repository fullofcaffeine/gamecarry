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

The analyzer does not create a backup plan or archive. It gives the backup
planner one owner for each grouped source path.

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

## How a world backup is planned

`planBedrockWorldBackup` plans the backup of one world folder that the user
selected. It is a pure function. It gives the manifest, the creation receipt,
and the payload list that the bundle writer needs, or one typed refusal.

```haxe
switch planBedrockWorldBackup({
  observation: snapshot.observation(),
  platform: BundlePlatform.Windows,
  creation: creationFacts
}) {
  case Success(plan): // plan.manifest, plan.creationReceipt, plan.payloads
  case Failure(problem): // problem.code, problem.message, problem.entries
}
```

The planner analyzes the selected folder alone. A pack inside the world is the
only match for its own reference, so a copy of the world in another folder has
no effect. The world and the packs inside it become one artifact.

Each entry of the folder has one of these results:

| Entry                                               | Result                                  |
| --------------------------------------------------- | --------------------------------------- |
| World file or pack file                             | Payload, copied exactly                 |
| The world's own `world.lock`                        | Stated exclusion; it has no world data  |
| Folder without a payload file                       | Stated exclusion; a bundle stores files |
| Other file that the inventory excludes, with reason | Refusal `contentNotAllowed`             |
| File that no rule recognizes                        | Refusal `contentUnknown`                |
| `level.dat` or `db/CURRENT` is not in the folder    | Refusal `worldIncomplete`               |
| Files or folders whose names differ only in case    | Refusal `pathCollision`                 |

A pack that is missing, damaged, unused, or not recognized does not stop the
backup, because the world files are still copied exactly. The manifest has a
warning, and the portability of the world becomes `unknown`.

The plan does not contain the folder name or the world name. The folder name is
part of a host path. The player's name for the world stays in `levelname.txt`,
which the bundle contains, so the manifest uses a general name.

The creation receipt uses the plan time for its start and its finish. The
manifest must cite that receipt before the writer starts, so no later time is
known. A plan is not a backup, and it does not say that one is verified.

## Why this does not scan a real machine yet

The package only creates plans and interprets canonical evidence. It has no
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

## A backup from a `.mcworld` file

`planBedrockWorldBackup` can also plan a backup from the files of one `.mcworld`
file. The caller then sets `worldSource` to `WorldFile`. The content rules are
the same. The manifest says what is different:

- `source.installationId` is `user-selected-mcworld-file`, and not
  `user-selected-folder`;
- the warning `minecraft.source-world-file` says that GameCarry does not know
  which program, device, or game version made the file; and
- `source.platform` names the system that read the file. The world can come from
  another system.

## Planning a `.mcworld` file

`planBedrockWorldFile` turns the manifest of one bundle into the list of files
of one `.mcworld` file. It accepts only a bundle with exactly one complete
Bedrock world. It leaves no file out: a bundle with a file that a backup never
has, such as `world.lock`, is refused. The function reads and writes no file, so
the Android application can use the same rule.
