# Minecraft Bedrock capability matrix

- **Status:** Accepted
- **Accepted:** July 31, 2026
- **Decision owner:** GameCarry project owner
- **Evidence checked:** July 31, 2026
- **Tracked by:** `GC-MC.1` / `gc-d5s.5.1`
- **Scope:** current Minecraft Bedrock on Windows, Android, iOS/iPadOS, and
  Xbox/PlayStation/Switch

## Outcome first

GameCarry can offer a complete, direct backup-and-restore workflow for supported
Minecraft Bedrock user content on Windows only after real-install restore
acceptance is complete. On Android and iOS it can open a user-selected GameCarry
bundle and hand standard Minecraft files to the operating system, but it cannot
silently scan or rewrite Minecraft's private storage. On consoles it can provide
the official Realms/account instructions; it cannot copy files into console game
storage.

That produces one honest product promise:

> One verified bundle, with the best available restore path for each artifact on
> each target.

"Best available" can mean a verified direct restore, a standard file handed to
Minecraft for import, an official account/Realms recipe, or an explicit
unsupported result. These outcomes are not interchangeable.

This document freezes the target contract. The product-owned Windows discovery
plan and its pure evidence interpreter are implemented. Live Windows traversal,
projection, restore, and mobile handoff are not implemented yet.

## How to read the evidence

Every material claim has one of these labels:

- **Official** — stated directly by Microsoft, Mojang, Google, Apple, or the
  selected framework's documentation.
- **Derived** — a narrow engineering conclusion from cited official facts. The
  underlying facts are official, but the exact GameCarry behavior is our design.
- **Product policy** — a deliberate safety or truthfulness rule owned by
  GameCarry.
- **Empirical required** — plausible and planned, but it needs a recorded test
  on a current game/device version before the product may promise it.
- **Unknown** — the evidence is insufficient. GameCarry must fail closed or show
  a limitation instead of guessing.

## Smallest useful mental model

GameCarry handles Minecraft content in three different ways:

```text
accessible game files -> exact raw copy -> compatible direct restore
exact raw copy        -> validated package -> Minecraft import handoff
account-managed item  -> official recipe   -> user redownloads or uses Realms
```

- An **exact raw copy** preserves the source directory without converting it. It
  is the authority for a compatible same-platform restore.
- A **projection** is a derived standard file such as `.mcworld` or `.mcpack`.
  It improves portability but does not replace the raw copy.
- A **handoff** means the operating system accepted a request to open or share a
  file with another app. It does not prove that Minecraft completed the import.
- A **confirmed import** means a supported observation or the user verified that
  the item appeared in Minecraft.

See [ADR 0004](../decisions/0004-raw-and-portable-payloads.md) for raw-versus-
projection ownership and
[ADR 0006](../decisions/0006-mobile-handoff-semantics.md) for the mobile handoff
lifecycle.

## Platform matrix

| Platform                                     | Discover and preserve                                                                                                                                                                                                                                                                                                                                                                                | Direct raw restore                                                                                                                                                                                                                                                                                      | Standard import path                                                                                                                                                                                                                                                                                    | GameCarry posture                                                                                                                                             |
| -------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Current Windows Bedrock (GDK, 1.21.120+)** | **Official + Derived.** Microsoft documents the new `%APPDATA%\Minecraft Bedrock\users\...\games\com.mojang` family and `minecraftWorlds`. GameCarry will enumerate documented candidates, validate their structure read-only, and report zero/multiple matches instead of guessing. Exact user-created worlds and deliberately supported packs can be copied while Minecraft is quiescent. [S1][S2] | **Empirical required + Product policy.** The target design is a journaled, rollback-capable restore to a compatible installation with Minecraft closed. A current real-install test must prove GameCarry's exact target mapping and post-restore game acceptance before this is advertised as complete. | **Official artifact; empirical GameCarry projection.** `.mcworld`, `.mcpack`, and `.mcaddon` are documented Bedrock containers. Minecraft documents `.mcworld` import and visible success messages. GameCarry-generated packages still require structural tests and real Minecraft acceptance. [S3][S4] | Primary complete implementation after `GC-MC.10`; backup can mature before raw restore is promoted.                                                           |
| **Legacy Windows Bedrock (UWP)**             | **Official location, compatibility only.** Microsoft documents the former `%LOCALAPPDATA%\Packages\Microsoft.MinecraftUWP_8wekyb3d8bbwe\LocalState\games\com.mojang` root. It is not the current default. [S1]                                                                                                                                                                                       | **Unknown until separately tested.** Do not silently treat a legacy UWP profile as interchangeable with current GDK storage.                                                                                                                                                                            | Same standard artifact family, subject to source/target version checks.                                                                                                                                                                                                                                 | Detect and explain legacy candidates; support requires an explicit compatibility fixture rather than an accidental fallback.                                  |
| **Android Bedrock**                          | **Official limitation.** Minecraft documents USB copying only for worlds created with its **External** storage setting; worlds in **Application** storage use Realms instead. Android scoped storage prevents an ordinary app from reading another app's app-specific directory, and Android 11+ blocks Storage Access Framework selection under `Android/data`. [S5][S6][S7]                        | **Unsupported baseline.** A store-distributed GameCarry app does not request broad or undocumented access to Minecraft's private/app-specific tree. A user-selected file outside that tree can be preserved, but that is not a private-tree restore.                                                    | **Official container + empirical handoff.** GameCarry may extract a verified `.mcworld`, `.mcpack`, or `.mcaddon` into its own temporary storage and ask Android to share/open it. The exact Minecraft chooser/import behavior must be recorded on a supported device. [S3][S8]                         | Import/export assistant. Direct mobile scanning is not an MVP promise. A manual USB/Realms recipe remains available for existing worlds.                      |
| **iOS/iPadOS Bedrock**                       | **Official platform boundary + Derived product rule.** A document picker grants access to items the user selects; it does not grant ambient access to another app's private container. GameCarry can preserve a selected `.gpb` or exported Minecraft artifact, not silently discover Minecraft's sandbox. [S9][S10]                                                                                 | **Unsupported baseline.** GameCarry does not manufacture a Minecraft sandbox path or claim private-tree writes.                                                                                                                                                                                         | **Official container + empirical handoff.** GameCarry may present a verified local file through the iOS share/open UI. The API's successful return proves the share interaction completed, not that Minecraft imported the item. Current-device Minecraft acceptance is required. [S3][S8]              | Import/export assistant with per-item user interaction and confirmation.                                                                                      |
| **Xbox, PlayStation, and Switch**            | **No supported GameCarry discovery surface identified.** This is an evidence-bounded statement, not a claim that no privileged platform tool can ever exist. GameCarry has no documented third-party API for scanning Bedrock console storage.                                                                                                                                                       | **Unsupported.** No console filesystem restore is in scope.                                                                                                                                                                                                                                             | **Official guided route.** Minecraft documents transferring a Bedrock world between devices by uploading it to a Realm and downloading it on the destination; this requires an active trial/subscription and current game versions on both devices. [S11]                                               | Guidance only and out of MVP. GameCarry may preserve instructions and compatible artifacts elsewhere, but it does not write console storage.                  |
| **macOS/Linux host**                         | No current local consumer Bedrock installation is assumed. A GameCarry desktop tool may store and inspect bundles there.                                                                                                                                                                                                                                                                             | Not applicable to local consumer Bedrock in this matrix.                                                                                                                                                                                                                                                | Artifacts may be stored or transferred for later import on a supported target.                                                                                                                                                                                                                          | Host utility only for the initial Bedrock scope. Bedrock Dedicated Server is a separate product shape and is not silently treated as a consumer installation. |

### Why Windows discovery does not hard-code one suffix

Microsoft's current documentation exposes two useful but slightly different
views of the GDK layout:

```text
creator deployment root:
%APPDATA%\Minecraft Bedrock\users\shared\games\com.mojang

non-server world example:
%APPDATA%\Minecraft Bedrock\users\<user id>\games\com.mojang\minecraftWorlds
```

The first is documented for creator artifacts after the GDK migration; the
second is documented where a normal Bedrock world is copied to a dedicated
server. [S1][S2] GameCarry therefore derives a safer rule: enumerate the
documented `users` family, validate candidate `com.mojang` structures, retain
the exact resolved root as evidence, and surface ambiguity. A literal
`users\shared` rule would be too narrow, while a recursive scan of all user
storage would be too broad.

Discovery remains read-only. A discovered directory does not automatically
authorize backup or restore; the host must grant the separately requested
filesystem capability.

The first product-owned implementation is in `packages/minecraft-bedrock-hx`. It
compiles the known-folder request and the bounded `Minecraft Bedrock/users/**`
observation into the generic discovery contracts. It reports missing,
inaccessible, uncertain, off-layout, and multiple results without publishing a
native path. Its tests use virtual path facts. Live Windows traversal remains
disabled until the separate native containment proof is complete.

## Artifact matrix

| Artifact                                                           | Preserve exact source?                                                     | Portable representation                                                                                | Restore/import claim                                                                                                         | Policy                                            |
| ------------------------------------------------------------------ | -------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------- |
| User-created world directory                                       | Yes, when the source root is accessible and authorized                     | `.mcworld`, a ZIP whose contents begin at the world root                                               | Direct Windows restore is empirical until `GC-MC.10`; native import is unconfirmed until Minecraft reports/owner confirms it | Supported target                                  |
| World-local behavior/resource packs                                | Preserve with their owning world                                           | Included in exported `.mcworld`; official docs show activated packs are copied into the exported world | Same lifecycle as the world; missing or conflicting dependencies reduce portability                                          | Supported with dependency evidence [S4]           |
| Standalone behavior/resource pack                                  | Yes when classified and authorized                                         | `.mcpack`                                                                                              | Structural validity does not prove Minecraft import                                                                          | Supported target [S3]                             |
| Grouped add-on                                                     | Preserve each classified source artifact                                   | `.mcaddon` only when manifests and policy provide grouping evidence                                    | Never group unrelated packs merely because they share a directory                                                            | Supported later target [S3]                       |
| Skin/development packs                                             | Preserve only deliberately supported roots after fixture and policy review | Use the documented container appropriate to the classified content                                     | No blanket promise from filename alone                                                                                       | Future/explicit support                           |
| Marketplace, subscription, or otherwise protected content          | Do not copy as if local bytes grant entitlement                            | Account/Marketplace reference or instructions                                                          | User signs in and redownloads through official services                                                                      | Excluded by default; conservative review required |
| Minecraft app, launcher, store package, or game files              | No                                                                         | Official reinstall/store recipe                                                                        | User reinstalls through the authorized platform                                                                              | Forbidden for bundle capture [S12]                |
| Account tokens, credentials, payment data, logs, caches, and locks | No                                                                         | None; instructions may name the official sign-in flow                                                  | Never restored by GameCarry                                                                                                  | Forbidden/private or nonportable                  |
| Unknown sibling under a candidate root                             | No automatic copy                                                          | None until classified                                                                                  | Report as unknown; do not silently widen a glob                                                                              | Fail closed                                       |

Minecraft defines `.mcworld` as a ZIP archive containing the files needed to
load a Bedrock world, `.mcpack` as a zipped resource or behavior pack, and
`.mcaddon` as a ZIP that can contain `.mcpack` or `.mcworld` files. [S3]
GameCarry still validates archive paths, contents, size limits, manifests, and
provenance before calling one of those files a projection.

## Version compatibility contract

GameCarry must record at least the source Minecraft edition, observed version,
plugin version, projection transform version, and target evidence used by a
restore plan.

| Source versus target            | Decision                                                                                                                                                                                     |
| ------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Same observed supported version | Eligible for planning, not automatic success. Direct restore still requires target discovery, quiescence, preflight, rollback, and post-restore verification.                                |
| Source older than target        | May be eligible after fixtures and a real acceptance lane prove Minecraft upgrades that artifact family. Preserve the raw source unchanged.                                                  |
| Source newer than target        | **No downgrade promise.** Reject or require an explicit supported conversion path. Minecraft Editor's documentation directs creators to Chunker when exporting for a previous version. [S13] |
| Version missing or unrecognized | Fail closed for direct restore. The user may retain a verified backup and receive a limitation report.                                                                                       |
| Preview/beta versus stable      | Treat as distinct installations and compatibility domains unless a focused fixture proves a supported path.                                                                                  |
| Realms transfer                 | Follow the official requirement that both devices use the most recent Minecraft version. [S11]                                                                                               |

Minecraft also documents that client/server protocol compatibility can change
between minor releases and even patch releases. [S2] That is not a direct world
format guarantee, but it is strong evidence against inventing a broad "all
Bedrock versions are compatible" rule.

## Honest operation and receipt states

The UI and receipts use evidence-bearing states rather than one optimistic
`success` flag:

| State                        | What it proves                                                                                | What it does not prove                                                            |
| ---------------------------- | --------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------- |
| `verified`                   | The `.gpb` entries and manifest passed GameCarry integrity checks                             | Minecraft can import or run every item                                            |
| `copied`                     | Bytes were copied to the planned destination                                                  | The destination is compatible or Minecraft loaded them                            |
| `restored_and_verified`      | A direct restore committed and GameCarry's post-state checks passed                           | Compatibility with a game version not covered by the accepted matrix              |
| `handoff_started`            | GameCarry invoked the supported OS share/open flow for the exact verified artifact            | Minecraft was selected, accepted the file, or completed import                    |
| `user_confirmation_required` | GameCarry cannot authenticate the target app's final state                                    | Failure; it is an honest pending/unknown outcome                                  |
| `import_confirmed`           | A supported observation or explicit user confirmation says the artifact appeared in Minecraft | That unrelated artifacts were also imported                                       |
| `unsupported`                | The matrix or policy has no safe operation for this item/target                               | The artifact was lost from the bundle if raw preservation was otherwise supported |

For mobile, the normal sequence is:

```text
verified projection
  -> copied to bounded GameCarry temporary storage
  -> handoff_started
  -> user_confirmation_required
  -> import_confirmed OR retained as unconfirmed
```

Expo's current sharing API opens the platform action sheet and returns
`Promise<void>`; it does not return a Minecraft import receipt. [S8] GameCarry
therefore cannot upgrade `handoff_started` to `import_confirmed` automatically
on that evidence alone.

## Safety and ownership decisions

1. **Minecraft must be quiescent for raw capture or restore.** This is a
   GameCarry safety policy because world data includes a live database. The
   final implementation needs a preflight and a real concurrent-write test; a
   folder existing is not proof it is safe to copy.
2. **Windows restore is transactional.** GameCarry stages all writes, preserves
   a rollback source, commits through the restore engine, and verifies the
   post-state. A failed verification is not reported as restored.
3. **Mobile access is user-scoped.** Android document URIs and iOS selected-file
   URLs are opaque capabilities supplied by the OS. Shared Haxe code cannot
   manufacture paths to expand them.
4. **No platform-control bypass.** GameCarry will not request unsupported
   `Android/data` traversal, private iOS sandbox access, or console filesystem
   access as a baseline feature.
5. **No entitlement laundering.** Locally present Marketplace bytes, tokens, or
   application files are not treated as portable proof of purchase. The game
   itself is reinstalled through official channels.
6. **Standard suffixes are not proof.** A file named `.mcworld` is not accepted
   until its archive structure and safety constraints pass. A safe ZIP is still
   not called imported until Minecraft acceptance is observed.

## Required evidence before a capability is promoted

- **Windows discovery:** virtualized tests for `shared`, user-ID, missing,
  inaccessible, legacy, Preview, and multiple-candidate layouts; then a redacted
  current-install probe.
- **Windows raw backup:** a quiescent real world, exact bundle verification, and
  byte-level source/provenance evidence.
- **Windows raw restore:** restore to a separate compatible profile, verify the
  target, launch/load through Minecraft, and prove rollback under injected
  failure.
- **Portable projections:** deterministic archive fixtures, adversarial archive
  checks, manifest/dependency validation, and a current Minecraft import.
- **Android:** one supported real device that opens/verifies a desktop-created
  `.gpb`, hands one projection to Minecraft, and records user-confirmed import
  without private-tree traversal.
- **iOS/iPadOS:** the equivalent current real-device flow using the system
  document/share UI and security-scoped access lifecycle.
- **Console guidance:** re-check the official Realms/account procedure at
  release time; do not imply direct GameCarry execution.
- **Every release:** re-check official paths, storage restrictions, standard
  artifact definitions, usage policy, and the supported-version table.

## Explicit owner decisions

Accepting this matrix means accepting all of these product limitations:

- Windows is the first direct Bedrock backup/restore platform.
- Android and iOS are honest bundle inspectors and import assistants, not silent
  Minecraft scanners.
- Console support is instructions/Realms only and is out of MVP.
- The Minecraft application, protected game assets, Marketplace entitlement
  material, and credentials are not copied.
- Newer-to-older restore is unsupported unless an explicit conversion and real
  acceptance lane is added.
- A mobile OS handoff is never labeled as a completed import without further
  evidence.
- No current row turns green merely because this document exists; implementation
  Beads own the fixtures and acceptance evidence.

## Official sources

All sources were accessed July 31, 2026.

- **[S1]** Microsoft Learn,
  [GDK Migration on Windows (from Minecraft 1.21.120)](https://learn.microsoft.com/en-us/minecraft/creator/documents/gdkpcprojectfolder?view=minecraft-bedrock-stable)
  — current GDK creator root, Preview root, and legacy UWP root.
- **[S2]** Microsoft Learn,
  [Getting Started with Bedrock Dedicated Server](https://learn.microsoft.com/en-us/minecraft/creator/documents/bedrockserver/getting-started?view=minecraft-bedrock-stable)
  — current non-server world path example, world folder structure, and version
  mismatch guidance.
- **[S3]** Microsoft Learn,
  [Minecraft File Extensions](https://learn.microsoft.com/en-us/minecraft/creator/documents/minecraftfileextensions?view=minecraft-bedrock-stable)
  — `.mcworld`, `.mcpack`, `.mcaddon`, `.mctemplate`, and `.mcproject` meanings.
- **[S4]** Microsoft Learn,
  [Create a World Template from an Exported World](https://learn.microsoft.com/en-us/minecraft/creator/documents/createaworldtemplate?view=minecraft-bedrock-stable)
  — world export/import, archive-root structure, embedded packs, duplicate UUID
  failures, and visible import confirmation.
- **[S5]** Minecraft Help,
  [Save a Backup of Minecraft: Bedrock Edition Worlds on Android](https://help.minecraft.net/hc/en-us/articles/26883028637965-Save-a-Backup-of-Minecraft-Bedrock-Edition-Worlds-on-Android)
  — External-storage USB backup path and Realms fallback for Application
  storage.
- **[S6]** Android Developers,
  [Access app-specific files](https://developer.android.com/training/data-storage/app-specific)
  — scoped storage and access limits for other apps' app-specific directories.
- **[S7]** Android Developers,
  [Access documents and other files from shared storage](https://developer.android.com/training/data-storage/shared/documents-files)
  — user-selected document/tree grants and Android 11+
  `Android/data`/`Android/obb` picker restrictions.
- **[S8]** Expo,
  [DocumentPicker](https://docs.expo.dev/versions/latest/sdk/document-picker/)
  and [Sharing](https://docs.expo.dev/versions/latest/sdk/sharing/) —
  selected-file access, cache-copy tradeoff, local-file sharing, and the
  observable return from the share UI.
- **[S9]** Apple Developer,
  [Providing access to directories](https://developer.apple.com/documentation/uikit/providing-access-to-directories)
  — user-selected directory access through the document picker.
- **[S10]** Apple Developer,
  [`startAccessingSecurityScopedResource()`](<https://developer.apple.com/documentation/foundation/nsurl/startaccessingsecurityscopedresource()>)
  — lifecycle for a security-scoped URL received from the system.
- **[S11]** Minecraft Help,
  [Use Realms to Transfer a Minecraft: Bedrock Edition World to Another Device](https://help.minecraft.net/hc/en-us/articles/4409165790605-Managing-Data-and-Game-Storage-in-Minecraft-Bedrock-)
  — upload/download sequence, active Realms requirement, and current-version
  prerequisite.
- **[S12]** Minecraft,
  [Usage Guidelines](https://www.minecraft.net/en-us/usage-guidelines) —
  prohibition on redistributing the games, alterations of the games, or game
  files.
- **[S13]** Microsoft Learn,
  [Minecraft Bedrock Editor Workflow](https://learn.microsoft.com/en-us/minecraft/creator/documents/bedrockeditor/editorworkflow?view=minecraft-bedrock-stable)
  — `.mcworld` export/import and the instruction to use Chunker for a previous
  version.

## Known evidence gaps

- The official Minecraft Help pages establish Android USB/Realms and
  cross-device Realms procedures, but GameCarry's exact Android/iOS chooser and
  Minecraft-import behavior remains device/version evidence, not an inferred
  guarantee.
- The two official Windows GDK path presentations must be reconciled by the
  redacted real-install study and structure validation, not by choosing the one
  that makes implementation easiest.
- No official GameCarry-suitable console filesystem API was identified in this
  review. If an official capability appears later, it requires a new matrix
  revision and platform acceptance rather than a silent scope expansion.
- Marketplace classification needs its own conservative inventory/policy Bead;
  this matrix establishes exclusion by default but does not pretend every
  on-disk file can already be attributed correctly.
