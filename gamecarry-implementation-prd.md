# GameCarry — Implementation-Grade Product Requirements Document

**Working name:** GameCarry
**Document status:** Implementation-ready planning baseline, v0.1
**Date:** July 27, 2026
**Initial game target:** Minecraft: Bedrock Edition
**Primary implementation language:** Haxe compiled to strict TypeScript with Genes
**Project-management authority:** Beads (`bd`)
**Intended first implementer:** Codex or another coding agent operating under Beads

> “Minecraft Bedrock” is the intended target. “Blackrock” in the originating request is treated as a typo.

---

## 1. Executive decision

Build GameCarry as a **new downstream product monorepo**, not inside the Genes compiler repository.

Use this stack:

- **Shared authored logic:** Haxe.
- **Compiler:** Genes in strict TypeScript mode.
- **Desktop shell:** Electron, packaged with Electron Forge and built with Vite.
- **Mobile shell:** Expo / React Native using development builds. Start with Expo FileSystem, DocumentPicker, Sharing, SecureStore, and AuthSession; add a local Expo Module only when a measured capability gap requires Swift/Kotlin.
- **First executable surface:** a headless Node CLI compiled from Haxe through Genes.
- **Desktop worker:** an Electron utility process running the backup engine outside the renderer and main UI process.
- **Mobile I/O strategy:** wrap Expo’s supported file/document/share APIs behind typed Haxe-facing capabilities. Run an early large-file/archive conformance spike; introduce a narrow local Expo Module only if safe ZIP64 inspection/extraction, hashing, provider-URI lifetime, or handoff acceptance cannot be met without it.
- **Workspace:** pnpm workspaces plus Lix/Haxe lockfiles; do not introduce a monorepo orchestrator until the plain workspace scripts become measurably inadequate.
- **Initial backup targets:** local filesystem and OS document providers. This already permits users to choose local folders and, where installed, cloud-backed providers. Add direct Dropbox and Google Drive APIs only after local/document-provider correctness is proven.
- **Archive:** one versioned `.gpb` file, physically a streaming ZIP64 archive in v1, containing an integrity-checked manifest, exact raw payloads where permitted, and cross-platform/native-import projections where available.
- **Plugin model:** declarative, capability-scoped, versioned, schema-validated, and safe by default. LLMs may generate candidate plugins, but generated plugins must not receive arbitrary code execution or unrestricted filesystem access.

Do **not** make “copy the entire installed Minecraft application” part of the Minecraft implementation. Minecraft’s published usage rules prohibit redistributing the game or game files. For Minecraft, GameCarry should back up user-owned/user-created content and record an official reinstall recipe. Whole-installation portability remains a later, opt-in capability only for games whose licensing, DRM, platform packaging, and plugin policy explicitly allow it.

---

## 2. The feasibility truth the product must communicate

The desired experience is possible, but not as a universal “copy every byte into every installation” promise.

GameCarry must model portability per artifact and per source/target pair:

1. **Exact same-platform restore** — copy the original files back to a compatible installation.
2. **Cross-device native import** — convert or package content into files the game itself can import, such as Minecraft Bedrock `.mcworld`, `.mcpack`, and `.mcaddon` files.
3. **Guided/account restore** — direct the user to sign in, redownload entitlements, use Realms, or use the official launcher/store.
4. **Unsupported/nonportable** — explicitly report that an item cannot safely or legally be moved.

For Minecraft Bedrock:

- Windows allows direct discovery of the documented `com.mojang` user-content tree.
- Android 10+ scoped storage prevents a normal app from freely traversing another app’s private/app-specific storage. Android 11+ also prevents the Storage Access Framework from granting access to `Android/data` and `Android/obb` trees.
- iOS does not permit GameCarry to silently traverse Minecraft’s private sandbox. GameCarry can work with files the user exports or selects through Files/document-picker flows and can hand standard Bedrock package files back to Minecraft.
- Consoles do not expose a general third-party file-restoration surface. Realms or other official game flows are the realistic bridge.

The product’s promise should therefore be:

> **One verified bundle, with the best available restore path for every artifact on every supported target.**

It must never claim “fully restored” when it only handed a file to another app. Receipts must distinguish `verified`, `copied`, `handoff_started`, `user_confirmation_required`, and `unsupported`.

---

## 3. Product vision

GameCarry makes game state understandable, portable, recoverable, and auditable.

A user should be able to:

1. Select a detected game installation.
2. See exactly what GameCarry can preserve: worlds, saves, mods/add-ons, maps, configuration, screenshots, user projects, and other plugin-defined artifacts.
3. See what is portable to a chosen target before creating the backup.
4. Create one bundle to a local folder, removable drive, Dropbox, or Google Drive.
5. Inspect and verify that bundle without restoring it.
6. Restore it into another compatible installation with conflict handling and rollback.
7. On mobile, open one bundle and sequentially import the compatible world/add-on packages into the game.
8. Install a reviewed plugin for another game without changing the GameCarry engine.
9. Use an LLM-assisted workbench to create a candidate plugin from documentation and safe filesystem observations, then validate it deterministically before trusting it.

---

## 4. Product principles

### 4.1 Plans before effects

Plugins do not directly mutate the filesystem. They produce typed `BackupPlan` and `RestorePlan` values. The engine validates the plan, obtains user approval when required, executes through capability-limited adapters, and emits receipts.

### 4.2 Exact preservation plus portable projections

When direct source access exists, preserve the exact source representation. Also create target-native projections when they improve portability. For Minecraft, a bundle may contain both:

- the exact world directory for a same-platform restore; and
- a generated `.mcworld` projection for mobile/native import.

The projection never replaces the raw authority.

### 4.3 Fail closed

Unknown artifact kinds, unknown plugin versions, unsupported restore transforms, suspicious archive entries, active game writes, invalid manifests, and unverifiable hashes must stop or downgrade the operation. They must not silently become “best effort success.”

### 4.4 Local first and server optional

No GameCarry account or central backend is required for the MVP. Backups happen on the user’s device. Direct cloud access uses user-owned provider accounts and least-privilege OAuth. A future plugin catalog may be served statically with signatures.

### 4.5 A plugin is not ambient authority

A plugin declares the capabilities it needs. The host owns filesystem, archive, registry, process, launch, document-provider, network, and credential effects. Dynamic plugins do not receive arbitrary Node, shell, Swift, Kotlin, or JavaScript execution.

### 4.6 Haxe owns semantic application logic; native systems own platform facts

Use Haxe/Genes for domain models, planning, validation, state machines, codecs, cloud protocols, and UI/view models. Use narrow TypeScript, Swift, or Kotlin adapters only where the platform’s native APIs require them.

### 4.7 Genes remains a compiler, not the product framework dump

Product adapters start in GameCarry. A deficiency moves into Genes only after a package-neutral downstream fixture proves that the compiler or its generic interop layer is the correct owner.

---

## 5. Goals

### 5.1 MVP goals

- Detect a supported Minecraft Bedrock installation on Windows.
- Inventory worlds and known global packs.
- Show a capability/portability report before backup.
- Create a streaming, integrity-checked `.gpb` bundle without loading the whole backup into memory.
- Verify a bundle independently.
- Restore to another compatible Windows Bedrock installation transactionally.
- Generate standard Bedrock import artifacts for worlds and supported add-ons.
- Open a `.gpb` on Android and iOS, list its contents, extract selected portable artifacts, and hand them to Minecraft using native file-open/share flows.
- Save/open bundles through local filesystem and OS document providers.
- Provide a headless CLI and an Electron desktop UI.
- Implement the core and first-party Minecraft plugin predominantly in Haxe via Genes.
- Establish a reusable, safe plugin contract and fixture harness.
- Seed and execute the roadmap through Beads.

### 5.2 Near-term goals after MVP

- Direct Google Drive integration with resumable upload/download.
- Direct Dropbox integration with upload sessions.
- Optional end-to-end encrypted bundles.
- Scheduled desktop backups.
- Android background upload where OS policy and reliability permit it.
- LLM-assisted plugin workbench with redacted probes and deterministic validation.
- Additional games whose saves are ordinary files/directories.
- Install-recipe capture for launchers and stores.

### 5.3 Long-term goals

- Signed public plugin catalog.
- Delta/incremental backups and cross-bundle deduplication.
- Same-platform whole-installation capture for explicitly supported DRM-free games.
- Game-specific migrations, version transforms, and save repair tools.
- Optional Tauri or native desktop shell consuming the same contracts, without changing the core engine.

---

## 6. Non-goals

The following are explicitly outside the MVP:

- Bypassing DRM, platform licensing, anti-cheat, encryption, entitlement checks, or store restrictions.
- Redistributing Minecraft binaries or protected game assets.
- Copying account tokens, passwords, session cookies, device secrets, or payment data.
- Claiming that Marketplace purchases can be made portable by copying local files. Purchases and entitlements remain account/provider managed.
- Automatic direct access to Minecraft’s private iOS sandbox.
- Automatic direct access to protected `Android/data` or `Android/obb` directories in a normal store-distributed Android app.
- Console filesystem restore.
- Arbitrary executable JavaScript in downloaded plugins.
- A central hosted backup service.
- Perfect UI reuse between React DOM and React Native at the cost of awkward platform UX.
- Moving product-specific Electron/Expo bindings into Genes before they have a second real consumer.

---

## 7. Users and primary use cases

### 7.1 Player with a new device

The player has Bedrock worlds on Windows and wants them on Android or iOS. GameCarry creates one `.gpb`, then the mobile app exposes each `.mcworld`/add-on for native Minecraft import.

### 7.2 Player reinstalling Windows

The player creates a complete supported Bedrock user-content backup, reinstalls Minecraft through the official store/launcher, then restores the exact raw data tree with rollback protection.

### 7.3 Parent managing family game data

The parent stores verified backups in a synced folder or cloud provider and can inspect what each bundle contains without launching Minecraft.

### 7.4 Mod/add-on creator

The creator backs up development packs, editor projects, world templates, and test worlds, with explicit opt-in for development artifacts.

### 7.5 Plugin author

The author defines a game’s installations, data roots, artifact classes, validation rules, and restore mappings using the plugin schema and fixture harness.

### 7.6 AI-assisted plugin maintainer

The maintainer gives an LLM official documentation and redacted read-only probe output. The LLM proposes a plugin update, but deterministic schema validation, fixtures, dry-run plans, and human review remain mandatory.

---

## 8. Portability vocabulary

Every artifact must have an explicit portability classification.

```haxe
enum PortabilityClass {
  CrossPlatform;       // safe across supported OS/device targets
  SameGameFamily;      // e.g. Bedrock-to-Bedrock, with version constraints
  SamePlatform;        // Windows-to-Windows, Android-to-Android, etc.
  SameInstallation;    // useful only for the exact edition/profile/channel
  AccountManaged;      // record reference/instructions; do not copy as authority
  Protected;           // must not be copied by default
  Unknown;             // fail closed until classified
}

enum RestoreMechanism {
  DirectCopy;
  Merge;
  NativeImport;
  GuidedExternalFlow;
  InstallRecipe;
  Unsupported;
}
```

A user-facing compatibility report must be generated from these values rather than from hard-coded marketing copy.

---

## 9. Platform capability matrix

The evidence-backed, release-sensitive contract lives in
[`docs/minecraft/BEDROCK_CAPABILITY_MATRIX.md`](docs/minecraft/BEDROCK_CAPABILITY_MATRIX.md).
This PRD table summarizes the target posture; it is not acceptance evidence by
itself.

| Source or target | Direct discovery | Exact raw backup | Exact raw restore | Native import/export bridge | MVP posture |
|---|---:|---:|---:|---:|---|
| Current Windows Bedrock | Yes, through validated documented GDK candidates | Planned and must be proven while the game is quiescent | Planned with rollback; current real-install acceptance is required before promotion | Documented `.mcworld`, `.mcpack`, and `.mcaddon` containers; GameCarry output still needs real import acceptance | Primary complete implementation after acceptance |
| Android Bedrock | No baseline traversal of another app's `Android/data`; only user-selected/exported inputs | Only user-selected/exported content | No direct private-tree restore | Standard files through Android handoff; import remains unconfirmed until observed | Import/export assistant, not silent full scanner |
| iOS/iPadOS Bedrock | No private-sandbox traversal; only user-selected files/provider handles | Only user-selected/exported content | No direct private-tree restore | Standard files through document/share/open UI; import remains unconfirmed until observed | Import/export assistant |
| Xbox/PlayStation/Switch | No supported GameCarry discovery surface identified | No | No | Guided official Realms/account route | Out of MVP |
| macOS/Linux | No current local consumer Bedrock target assumed | N/A for local consumer Bedrock | N/A for local consumer Bedrock | Can inspect/store bundles | Desktop shell remains useful for other games later |

The UI must display this matrix dynamically for the selected game/plugin version.

---

## 10. Stack decision

### 10.1 Recommended stack: Electron + Expo

Electron and Expo are the right first combination for this product because they maximize reuse of Haxe-generated TypeScript while still providing the native APIs a file-heavy mobile app needs.

#### Desktop

- Electron.
- Electron Forge for packaging, signing integration, and distributable makers.
- Vite for main/preload/renderer builds.
- React DOM in the renderer.
- A sandboxed renderer with context isolation.
- A tiny preload bridge exposing a typed GameCarry RPC contract.
- A utility process for scanning, hashing, archive work, and restore execution.
- Node filesystem/crypto/process APIs only in privileged processes.

#### Mobile

- Expo / React Native.
- Expo Router for navigation, with thin convention-owned TS route wrappers importing Haxe-generated screens or view models.
- Expo development builds from the beginning; do not design around Expo Go.
- Continuous Native Generation / prebuild.
- Use `expo-file-system` streams/FileHandle, `expo-document-picker`, `expo-sharing`, `expo-secure-store`, and `expo-auth-session` first.
- Add a local Expo Module in Swift/Kotlin only after a capability/benchmark Bead proves the supported Expo APIs plus a vetted library cannot meet safe streaming ZIP64, hash, URI-lifetime, or file-handoff requirements.
- React Native UI authored in Haxe where ergonomically sound, backed by curated externs/facades.

#### Shared

- Haxe domain, planner, validators, bundle codecs, plugin model, state machines, and cloud protocol logic.
- Strict TypeScript output from Genes.
- JSON Schema generated from or checked against the authoritative Haxe schema definitions.
- Platform interfaces injected into shared Haxe code.

### 10.2 Why not Tauri 2 first

Tauri 2 is a credible later shell: it supports desktop and mobile and provides a capability-oriented plugin model. It would, however, move much of the privileged engine into Rust plus Swift/Kotlin, reduce direct Node/npm reuse, and exercise Genes less deeply. For this project’s stated goal—using Haxe/Genes as the main semantic surface—Electron + Expo is the better first architecture.

The core must still be shell-neutral enough that a Tauri adapter could be added later.

### 10.3 Why not one universal UI from day one

React Native Web inside Electron could maximize UI reuse, but it should not be a hard constraint. Share domain state, use cases, validation, design tokens, icons, and view models first. Share UI components only when they remain natural on both desktop and mobile. A desktop backup/restore tree and a mobile handoff flow have materially different interaction needs.

---

## 11. Haxe and Genes: concrete benefits

### 11.1 One typed semantic core across runtimes

The same Haxe models and use cases can compile to strict TypeScript for Electron’s Node environment and Expo’s JavaScript environment. Platform effects sit behind explicit interfaces.

### 11.2 Better plugin and restore-state modeling

Haxe enums and abstracts make illegal states harder to represent. Backup and restore plans can be exhaustive, rather than collections of loosely shaped JavaScript objects.

### 11.3 Macros can remove repetitive, risky glue

Use macros to generate:

- JSON codecs and validators;
- JSON Schema;
- plugin registries;
- typed RPC channel declarations;
- redaction rules;
- capability declarations;
- test fixture indexes;
- manifest-version migration tables.

Do not use macros to hide effectful behavior or make debugging opaque.

### 11.4 Generated TypeScript is a useful review artifact

Genes emits reviewable strict TypeScript/TSX. That gives two type-checking passes: Haxe validates authored semantics; TypeScript validates integration with Electron, Expo, React, React Native, and provider declarations.

### 11.5 Precise JS boundary types already exist

The attached Genes snapshot already provides strict TypeScript output, split ESM, import helpers, package-shape checks, React/HXX support, `Undefinable`, `Unknown` and narrowing helpers, source maps, deterministic tests, dts2hx integration, and experimental ts2hx. These are directly relevant to Node/Electron/Expo interop.

### 11.6 Downstream pressure improves Genes honestly

A separate product repository exposes real package resolution, Metro, Electron subpath imports, native-module declarations, and runtime boundaries. That is a better compiler test than embedding the application in the compiler repository.

### 11.7 AI-engineering advantages

- Agents work against a smaller, stable Haxe semantic surface.
- Generated TS is deterministic evidence rather than the primary handwritten authority.
- Compiler gaps can be reduced into small fixtures.
- Plugin manifests and plans are machine-readable and easy to validate.
- The same contract can produce tests, documentation, and UI descriptions.

### 11.8 Costs and limitations

- Expo/React Native bindings will require curated work.
- Swift/Kotlin may still be necessary for safe high-volume archive, provider-URI, or handoff behavior, but it should be introduced only after an executable capability spike proves the gap.
- Type declaration churn in the JS ecosystem must be managed through pinned versions and package-shape tests.
- Debugging may cross Haxe, generated TS, JavaScript runtime, and native code.
- Overusing macros or forcing every UI surface into Haxe would reduce maintainability.
- Genes must not receive product-specific hacks merely to avoid a small explicit adapter.

### 11.9 Attached Genes snapshot audit and pressure plan

The supplied snapshot identifies itself as Genes `1.39.0`, requires Node `>=22.22.0`, uses Lix for Haxe dependencies, and currently manages its own repository with Yarn 1. That does **not** require GameCarry to use Yarn; GameCarry can consume a pinned Genes release/commit while using pnpm for its downstream application workspace.

The snapshot already has unusually relevant deterministic lanes: strict TypeScript/TSX generation, dual/classic output checks, package-shape and binding-identity probes, TypeScript narrowing tests, React/HXX and React-hook tests, source-map checks, output/artifact transaction tests, downstream contract tests, `dts2hx`, and experimental `ts2hx`. GameCarry should reuse those architectural patterns rather than creating a parallel ad hoc compiler test culture.

Create a downstream acceptance matrix with reduced fixtures for:

1. Node ESM, package export maps, built-in modules, async iteration, streams, `Uint8Array`, `ArrayBuffer`, `Blob`, and large integer wire representations.
2. Electron main/preload/renderer typing, process-specific APIs, context-bridge RPC, utility-process entrypoints, and packaged-runtime module resolution.
3. Metro/React Native conditional exports, platform-specific module selection, source maps under Hermes, JSX/HXX event variance, and large React Native declaration graphs.
4. Expo FileSystem/FileHandle, DocumentPicker, Sharing, SecureStore, AuthSession, opaque URI/handle types, and—only if authorized—local Expo Module declarations.
5. Deterministic generated output and package ownership when the same Haxe semantic package is consumed by Node, Electron renderer, and Expo bundles.

A failure in this matrix belongs to one of three lanes:

- **Genes compiler:** emitter, import/binding identity, package-shape, type-lowering, source-map, deterministic-output, or generic JS/TS interop semantics.
- **Future Genes ecosystem packages:** stable, product-neutral Electron/React Native/Expo externs or safe facades that have at least a second real consumer and independent release needs.
- **GameCarry:** backup/restore domain logic, plugin contracts, archive policy, cloud behavior, Minecraft rules, Electron process orchestration, and any product-specific native module.

This boundary lets GameCarry exercise Genes aggressively while preventing the compiler repository from becoming a version-coupled collection of every npm framework.

---

## 12. Repository and package boundaries

### 12.1 New product repository

Recommended working repository name: `gamecarry`.

```text
gamecarry/
  AGENTS.md
  README.md
  package.json
  pnpm-workspace.yaml
  lixfile.json
  haxe_libraries/
  .beads/
  apps/
    cli/
    desktop/
    mobile/
  packages/
    contracts-hx/
    domain-hx/
    engine-hx/
    plugin-sdk-hx/
    plugin-minecraft-bedrock-hx/
    ui-model-hx/
    ui-desktop-hx/
    ui-mobile-hx/
    platform-node/
    platform-electron/
    platform-expo/
    cloud-core-hx/
    cloud-google-drive-hx/
    cloud-dropbox-hx/
  native/                 # create only if the mobile capability spike requires it
    expo-gamecarry-io/
  schemas/
    game-plugin.schema.json
    game-portable-bundle.schema.json
    operation-receipt.schema.json
  fixtures/
    plugins/
    minecraft-bedrock/
    malicious-archives/
  tools/
    build/
    plugin-authoring/
    fixture-generator/
  docs/
    PRD.md
    architecture/
    decisions/
    threat-model/
```

Not every directory must be created in the first commit. Bootstrap only the packages needed by the current Bead.

### 12.2 What belongs in GameCarry initially

- Electron externs/facades used by this product.
- Expo and React Native externs/facades.
- Optional local Expo module, created only when the mobile capability spike justifies it.
- Typed RPC layer.
- Archive, filesystem, process, credential, and cloud adapters.
- Plugin schema and Minecraft plugin.

### 12.3 What belongs in Genes

Only generic compiler or generic ecosystem-interoperability fixes, proven by a reduced failing fixture. Candidate pressure points include:

- Electron process-specific subpath imports and ESM package shapes;
- Metro/React Native package conditions and extensionless imports;
- platform-specific module suffixes;
- large `.d.ts` ingestion for React Native/Expo packages;
- `ArrayBuffer`, typed-array, `Blob`, stream, or async-iteration types;
- source maps under Metro/Hermes;
- generic custom JSX provider behavior.

These are investigation targets, not assumed defects.

### 12.4 Genes change gate

A GameCarry task may open a Genes task only when all are true:

1. A minimal package-neutral fixture reproduces the problem.
2. The issue is not solvable by an accurate extern, facade, build configuration, or thin adapter.
3. The proposed change has a clear semantic owner in the Genes architecture.
4. The fix includes strict TypeScript evidence and the relevant classic-output evidence or an explicit capability diagnostic.
5. Package-shape, runtime, source-map, and determinism tests are added as applicable.
6. GameCarry consumes a pinned Genes revision containing the fix.

### 12.5 Extraction policy

Do not create a public `genes-electron` or `genes-expo` repository before the APIs stabilize. Keep adapters in GameCarry until at least one second real consumer exists. At that point extract generic packages into a separate `genes-platforms` or similarly named ecosystem monorepo. Do not put Swift/Kotlin mobile module code in the Genes compiler repository.

---

## 13. Runtime architecture

```text
┌──────────────────────────────────────────────────────────────┐
│ UI                                                           │
│ Electron React DOM              Expo React Native            │
└───────────────┬──────────────────────────────┬───────────────┘
                │ typed commands/events        │
┌───────────────▼──────────────────────────────▼───────────────┐
│ Application/use-case layer (Haxe → strict TS)                │
│ inventory, plan, backup, verify, restore, cloud, history     │
└───────────────┬──────────────────────────────────────────────┘
                │ typed domain ports
┌───────────────▼──────────────────────────────────────────────┐
│ Core engine (Haxe → strict TS)                               │
│ plugin compiler, plan validator, manifest, receipts, policy  │
└───────────────┬──────────────────────────────────────────────┘
                │ capability interfaces
       ┌────────▼─────────┐                         ┌──────────▼─────────┐
       │ Desktop adapters │                         │ Mobile adapters    │
       │ Node/Electron    │                         │ Expo + opt. native │
       └────────┬─────────┘                         └──────────┬─────────┘
                │ filesystem/process/cloud/native APIs         │
┌───────────────▼──────────────────────────────────────────────▼┐
│ OS, game installation, local/document/cloud storage           │
└────────────────────────────────────────────────────────────────┘
```

### 13.1 Privilege boundaries on desktop

- **Renderer:** no Node integration; displays state and sends validated commands.
- **Preload:** exposes a small immutable API through context bridge.
- **Main process:** owns windows, dialogs, lifecycle, and utility-process supervision.
- **Utility process:** runs scans, hashes, ZIP operations, validation, and restore effects.
- **Plugin:** contributes data and plans, never direct process or filesystem authority.

Large file bytes must not be moved over renderer IPC. IPC carries plans, handles, progress, and receipts.

### 13.2 Mobile boundaries

- JavaScript/Haxe layer owns product state, plugin planning, and manifest semantics.
- Product-local adapters wrap Expo FileSystem, DocumentPicker, Sharing, SecureStore, and AuthSession. Expo FileSystem currently exposes streams and `FileHandle`, and can be configured for iOS open-in-place/file-sharing behavior.
- The mobile archive capability spike decides whether vetted JS/native packages are sufficient or a local Expo Module is required for ZIP64 entry inspection, bounded extraction, hashing, provider URI lifetime, or deterministic handoff.
- File/document references remain opaque capability values. Haxe code cannot manufacture arbitrary paths outside user-granted or app-owned storage.

---

## 14. Core domain contracts

The exact syntax may evolve, but Codex must implement equivalent strongly typed contracts before UI work.

```haxe
typedef GameId = String;
typedef PluginId = String;
typedef InstallationId = String;
typedef ArtifactId = String;
typedef BundleId = String;
typedef OperationId = String;

typedef GameInstallation = {
  final id:InstallationId;
  final gameId:GameId;
  final edition:String;
  final platform:PlatformId;
  final channel:Null<String>;
  final version:Null<GameVersion>;
  final roots:Array<GrantedRoot>;
  final evidence:Array<DetectionEvidence>;
}

typedef Artifact = {
  final id:ArtifactId;
  final kind:ArtifactKind;
  final displayName:String;
  final source:ArtifactSource;
  final portability:PortabilityClass;
  final sensitivity:SensitivityClass;
  final consistency:ConsistencyRequirement;
  final size:Null<Int64>;
  final metadata:ArtifactMetadata;
}

typedef BackupPlan = {
  final formatVersion:String;
  final operationId:OperationId;
  final plugin:PluginRef;
  final source:GameInstallation;
  final artifacts:Array<PlannedArtifact>;
  final exclusions:Array<PlanExclusion>;
  final warnings:Array<PlanWarning>;
  final requiredCapabilities:Array<CapabilityGrant>;
  final estimatedBytes:Null<Int64>;
}

typedef RestorePlan = {
  final formatVersion:String;
  final operationId:OperationId;
  final bundle:BundleSummary;
  final target:RestoreTarget;
  final actions:Array<RestoreAction>;
  final conflicts:Array<RestoreConflict>;
  final rollback:RollbackPlan;
  final warnings:Array<PlanWarning>;
}

typedef OperationReceipt = {
  final operationId:OperationId;
  final planDigest:String;
  final startedAt:String;
  final finishedAt:String;
  final outcome:OperationOutcome;
  final itemResults:Array<ItemReceipt>;
  final warnings:Array<ReceiptWarning>;
  final engineVersion:String;
  final plugin:PluginRef;
}
```

All serialized contracts require explicit `formatVersion`. Unknown major versions fail closed. Internally, sizes and offsets may use `Int64`; in JSON/wire contracts, any value that can exceed JavaScript’s safe-integer range must use a canonical base-10 string rather than a JSON number. Canonical manifest serialization must be versioned and deterministic (for example, a constrained RFC 8785-compatible profile with these integer-string rules).

---

## 15. Capability ports

Shared Haxe code depends on narrow interfaces, not Node or React Native APIs.

```haxe
interface InstallationDiscoveryPort {
  function discover(plugin:GamePlugin):Promise<Array<GameInstallation>>;
}

interface FileTreePort {
  function enumerate(root:RootHandle, query:TreeQuery):Promise<TreeSnapshot>;
  function stat(handle:EntryHandle):Promise<EntryStat>;
  function openRead(handle:EntryHandle):Promise<ReadHandle>;
  function createWrite(target:WriteTarget):Promise<WriteHandle>;
}

interface ArchivePort {
  function createZip64(request:ArchiveCreateRequest, progress:ProgressSink):Promise<ArchiveResult>;
  function inspect(request:ArchiveInspectRequest):Promise<ArchiveIndex>;
  function extractSafe(request:ArchiveExtractRequest, progress:ProgressSink):Promise<ExtractResult>;
}

interface HashPort {
  function hashFile(handle:EntryHandle, algorithm:HashAlgorithm):Promise<HashResult>;
}

interface QuiescencePort {
  function inspect(requirement:QuiescenceRequirement):Promise<QuiescenceState>;
}

interface RestoreEffectsPort {
  function prepare(plan:RestorePlan):Promise<PreparedRestore>;
  function commit(prepared:PreparedRestore, progress:ProgressSink):Promise<RestoreReceipt>;
  function rollback(prepared:PreparedRestore):Promise<RollbackReceipt>;
}

interface ExternalHandoffPort {
  function openWithGame(request:HandoffRequest):Promise<HandoffReceipt>;
}
```

Platform adapters may implement operations natively when crossing the JS/native boundary per chunk would be inefficient.

---

## 16. Plugin system

### 16.1 Plugin package

Use `.gcp` as the provisional plugin-package extension. It is a ZIP container with no executable code in the first dynamic-plugin version.

```text
plugin.gcp
  plugin.json
  README.md
  schemas/              # optional plugin-owned metadata schemas
  fixtures/             # synthetic, redistributable fixture trees
  assets/icon.png       # optional
  signatures/plugin.sig # required for catalog distribution, optional for local dev
```

### 16.2 Plugin manifest responsibilities

A plugin declares:

- game identity and editions;
- supported platforms and source/target pairs;
- installation detectors;
- logical data roots;
- include/exclude rules;
- artifact classifiers;
- portability and sensitivity classes;
- quiescence requirements;
- validators;
- portable projection rules;
- restore destinations and conflict policies;
- install-recipe metadata;
- required host capabilities;
- fixture cases;
- plugin compatibility with engine/schema versions.

### 16.3 Declarative capability vocabulary

Initial host operations should include:

- `known_folder.resolve`
- `environment.read_named`
- `package.detect`
- `registry.read` (desktop read-only)
- `process.detect`
- `filesystem.enumerate`
- `filesystem.read`
- `filesystem.write_granted`
- `filesystem.atomic_replace`
- `archive.zip`
- `archive.unzip_safe`
- `json.read`
- `json.query`
- `hash.compute`
- `document.open`
- `document.save`
- `external.open_file`
- `cloud.read`
- `cloud.write`

No `shell.exec`, unrestricted network, arbitrary dynamic import, or arbitrary native invocation in downloaded declarative plugins.

### 16.4 Plugin resolution expressions

Keep expressions intentionally small and auditable. Support values such as:

- known-folder references;
- environment-variable references from an allowlist;
- literal relative paths;
- platform predicates;
- existence checks;
- manifest JSON-field predicates;
- glob patterns rooted inside an already granted root;
- named built-in transforms.

Do not create a general-purpose scripting language in the MVP.

### 16.5 Procedural escape hatch

Some games will eventually require database APIs, registry writes, custom compression, or launcher integration. The first procedural escape hatch is a **first-party compiled adapter** shipped with GameCarry and selected by a manifest-declared adapter ID. Downloaded native or JavaScript code is deferred.

A future third-party procedural format should prefer a sandboxed WASM capability host, but only after a concrete game proves the need.

### 16.6 Plugin trust levels

```text
BuiltInReviewed       shipped with app, full declared host capability set
SignedCatalog         signed declarative package, capability approval required
LocalDeveloper        unsigned local package, developer mode warning
GeneratedCandidate    LLM/user generated, dry-run only until reviewed and promoted
Rejected              invalid, malicious, incompatible, or revoked
```

### 16.7 LLM-assisted plugin workflow

1. User creates a plugin workspace with `gamecarry plugin init`.
2. The tool records game/platform/edition and generates schema-aware prompts.
3. Read-only probes collect path names, file metadata, selected manifest snippets, and package identifiers. File contents are not uploaded by default.
4. Sensitive names and home-directory segments are redacted.
5. The LLM produces a candidate `plugin.json`, rationale, uncertainty list, and fixture plan.
6. `gamecarry plugin validate` checks schema, unknown capabilities, path containment, exclusion rules, and compatibility.
7. `gamecarry plugin test` runs synthetic fixtures.
8. `gamecarry plugin dry-run` executes discovery and produces a plan without reading payload bytes or writing anything.
9. A human reviews the inventory and exclusions.
10. The candidate is promoted to local trusted or submitted for signed review.

An LLM-generated plugin must never silently become trusted because its JSON parses.

---

## 17. Draft plugin manifest shape

This is illustrative; the authoritative schema must be created as an executable contract.

```json
{
  "schemaVersion": "gamecarry.plugin@1",
  "id": "gamecarry.minecraft-bedrock",
  "version": "0.1.0",
  "game": {
    "id": "minecraft-bedrock",
    "displayName": "Minecraft: Bedrock Edition",
    "publisher": "Mojang Studios / Microsoft",
    "editions": ["release", "preview"]
  },
  "engineCompatibility": {
    "minimum": "0.1.0",
    "maximumMajor": 1
  },
  "capabilities": [
    "known_folder.resolve",
    "process.detect",
    "filesystem.enumerate",
    "filesystem.read",
    "filesystem.write_granted",
    "archive.zip",
    "archive.unzip_safe",
    "hash.compute",
    "external.open_file"
  ],
  "installations": [
    {
      "id": "windows-release",
      "platform": "windows",
      "edition": "release",
      "root": {
        "kind": "environmentPath",
        "value": "%APPDATA%/Minecraft Bedrock/users/shared/games/com.mojang"
      },
      "quiescence": {
        "kind": "processAbsent",
        "processIds": ["minecraft"]
      }
    }
  ],
  "artifactRules": [
    {
      "id": "worlds",
      "root": "com.mojang",
      "path": "minecraftWorlds/*",
      "kind": "minecraft.world",
      "portability": "sameGameFamily",
      "projection": "minecraft.mcworld"
    },
    {
      "id": "behavior-packs",
      "root": "com.mojang",
      "path": "behavior_packs/*",
      "kind": "minecraft.behaviorPack",
      "portability": "sameGameFamily",
      "projection": "minecraft.mcpack"
    }
  ],
  "defaultExclusions": [
    "**/cache/**",
    "**/logs/**",
    "**/*.lock",
    "**/account*/**",
    "**/credentials*/**"
  ]
}
```

The real process detector must use verified executable/package identities, not the illustrative name above.

---

## 18. Game Portable Bundle (`.gpb`) format

### 18.1 Format goals

- one file for the user;
- streamable creation and extraction;
- standard ZIP tooling can inspect an unencrypted bundle;
- explicit versioning;
- per-entry integrity;
- exact source payload preservation;
- portable projections;
- independent verification;
- no hidden executable behavior;
- future migration path to encryption and incremental storage.

### 18.2 Physical representation

Version 1 is ZIP64 using `STORE` or `DEFLATE` per entry. The writer must not buffer the entire archive or entire large file in memory.

Use deterministic entry ordering. For one-pass streaming creation, write sorted payload entries and per-artifact metadata first, then the in-bundle creation receipt, then canonical `manifest.json`, then `manifest.sha256`; the ZIP central directory closes the archive. Do not emit duplicate manifest entries or depend on seek/backpatch behavior. Preserve source modification timestamps and platform metadata in the manifest rather than relying solely on ZIP metadata. Normalize archive-internal paths to UTF-8 forward-slash relative paths.

The in-bundle creation receipt records what the writer observed and emitted, but it cannot claim the independent verification that occurs only after the archive has been closed. Post-close verification and destination-publication receipts live in the local operation catalog or an explicit sidecar and reference the immutable bundle and manifest digests.

### 18.3 Layout

```text
example.gpb
  gamecarry/
    manifest.json
    manifest.sha256
    notices/
      README.txt
      minecraft-disclaimer.txt
    receipts/
      backup.json
  raw/
    <artifact-id>/...
  portable/
    <artifact-id>/world.mcworld
    <artifact-id>/pack.mcpack
  metadata/
    <artifact-id>.json
```

### 18.4 Manifest minimum fields

```text
schemaVersion
bundleId
createdAt
engineVersion
sourcePlatform
sourceGame / edition / version / channel
pluginId / pluginVersion / pluginDigest
backupMode
artifact list
  artifactId
  kind
  displayName
  portability
  sensitivity
  raw entries
  portable projections
  byte sizes
  SHA-256 hashes
  source metadata
  target compatibility
exclusions and reasons
warnings
plan digest
receipt reference
```

### 18.5 Integrity

- SHA-256 for each payload entry.
- A canonical manifest digest.
- Verification must stream every payload entry and compare size/hash.
- A bundle whose payload does not match the manifest is invalid.
- Missing, undeclared, duplicate, or ambiguous entries are invalid unless the schema explicitly designates them as ignorable extension data.
- A valid ZIP central directory alone is not sufficient.
- These hashes detect corruption and internal inconsistency; by themselves they do not prove publisher authenticity against an attacker who can rewrite the bundle and recompute hashes. Authenticity requires a future reviewed signature or authenticated-encryption layer.

### 18.6 Safety

Before extraction:

- reject absolute paths;
- reject `..` traversal after normalization;
- reject Windows drive/UNC paths;
- reject NUL and ambiguous separators;
- reject entries that collide under target filesystem case-folding or normalization;
- reject symlinks and special files by default;
- enforce maximum entry count, maximum individual size, maximum total uncompressed size, and compression-ratio limits;
- ensure every final destination remains within its staging root;
- never execute archive contents.

### 18.7 Raw and portable payloads

A raw payload is the fidelity authority for compatible direct restore. A portable projection is derived and must record:

- source artifact ID;
- projection type;
- transform version;
- transform digest;
- validation result;
- known losses or exclusions.

### 18.8 Encryption

Do not invent cryptography.

For the first public cloud release, add an optional encrypted envelope using a reviewed, streaming authenticated-encryption implementation. Requirements:

- modern AEAD;
- memory-hard passphrase derivation when passphrase mode is used;
- random per-bundle key when keychain mode is used;
- authenticated header and manifest;
- recovery-key export;
- no provider token or secret inside the bundle;
- cryptographic review and cross-platform test vectors.

Until that lands, plaintext cloud backup must be explicitly labeled and opt-in for preview builds. Local MVP may remain plaintext.

### 18.9 Future v2

Potential v2 additions:

- content-addressed chunks;
- cross-bundle deduplication;
- incremental manifests;
- multipart bundles for filesystem/provider limits;
- signatures and provenance chains.

Do not add these to v1 unless real backup sizes prove v1 inadequate.

---

## 19. Backup workflow

### 19.1 User flow

1. Choose game/installation.
2. GameCarry scans metadata only.
3. Show inventory and portability report.
4. Show exclusions, protected/account-managed items, warnings, estimated size, and target compatibility.
5. User chooses backup destination and optional target profiles.
6. Engine checks game quiescence and destination capacity.
7. Engine creates a plan digest.
8. Engine writes `<name>.gpb.partial`.
9. Files are read, hashed, written, and rechecked according to policy.
10. Portable projections are generated and validated.
11. The in-bundle creation receipt, canonical manifest, and manifest digest are written as the final entries; the archive is closed.
12. The completed partial bundle is independently verified, and a post-close verification receipt is recorded outside the immutable bundle.
13. The partial file is atomically renamed or provider-committed; publication receives its own terminal receipt state.
14. UI reports verified-and-published outcome and any artifact-level limitations.

### 19.2 Consistency

- Default requirement: the game is closed.
- A plugin may declare an artifact snapshot-safe while the game is running, but must prove this through fixtures/documentation.
- Record pre-read and post-read metadata. If a source changes during backup, fail that artifact or restart it; do not silently accept a torn snapshot.
- Lock files are excluded by default unless the plugin gives them semantic value.

### 19.3 Cancellation

- Cancellation stops new work.
- Active writes are closed safely.
- Partial local bundles are removed or retained as explicitly labeled resumable state.
- A cancelled operation never produces a final `.gpb` filename or success receipt.

---

## 20. Restore workflow

### 20.1 User flow

1. Open/select a bundle.
2. Verify bundle integrity before showing a restore button.
3. Choose target installation/device.
4. Generate a restore compatibility report.
5. Detect conflicts and require an explicit policy: keep both, skip, overwrite, or merge where the plugin supports it.
6. Check target version, game quiescence, permissions, and free space.
7. Stage all direct-copy payloads.
8. Create a rollback snapshot/journal for every destination that may change.
9. Validate staged output.
10. Commit using atomic directory replacement where possible; otherwise use a journaled sequence.
11. Re-scan and verify applied artifacts.
12. Roll back automatically on a failed commit or failed verification.
13. Emit item-level receipts.

### 20.2 Conflict policy

No silent overwrite. Each plugin declares which policies are legal per artifact kind.

For a Minecraft world, reasonable policies are:

- restore as a new world with a generated unique storage name;
- skip;
- replace after rollback snapshot.

Arbitrary file-level merge inside LevelDB/world storage is out of scope unless a Minecraft-specific merge implementation is later proven safe.

### 20.3 Mobile native-import restore

For mobile, “restore” may mean a sequence of handoffs:

1. Verify `.gpb`.
2. Extract one `.mcworld`/`.mcpack`/`.mcaddon` to app-controlled temporary storage.
3. Invoke the OS open/share flow targeting Minecraft.
4. Record `handoff_started`.
5. Return to GameCarry and ask the user to confirm the Minecraft result.
6. Mark `user_confirmed` separately; do not call it cryptographically verified.
7. Continue to the next item.

Temporary import files are deleted according to a clear retention policy.

---

## 21. Minecraft Bedrock first-party plugin

### 21.1 Supported first source

Minecraft Bedrock release on Windows 10/11.

The current Microsoft creator documentation identifies the release `com.mojang` path as:

```text
%APPDATA%\Minecraft Bedrock\users\shared\games\com.mojang
```

Preview builds require separate detection and must not be guessed from the release path.

### 21.2 Known content roots to inventory

- `minecraftWorlds`
- `behavior_packs`
- `resource_packs`
- `skin_packs`
- `development_behavior_packs`
- `development_resource_packs`
- other documented creator/editor roots discovered during the implementation spike

Each `minecraftWorlds` child may include world-scoped resource and behavior packs and must be treated as one coherent world artifact.

### 21.3 Required discovery spike

Before finalizing the plugin rules, Codex must create a Bead that:

- compares official documentation against at least two synthetic and one owner-provided redacted inventory;
- identifies release versus Preview paths;
- identifies settings, templates, editor projects, caches, logs, locks, account data, and protected Marketplace data;
- records uncertainty rather than globbing the entire tree;
- creates redistributable synthetic fixtures without Mojang assets.

### 21.4 Default backup profile: “Complete user content”

Include:

- worlds and world-embedded packs;
- imported/user-created behavior and resource packs;
- user-created skin packs when safe and legally appropriate;
- opted-in development packs;
- opted-in editor projects/templates;
- known user configuration that is safe and meaningful for same-platform restore.

Exclude:

- credentials, account/session data, tokens;
- caches, logs, crash reports, locks, temporary files;
- game binaries;
- entitlement databases as a restoration authority;
- protected/encrypted Marketplace payloads unless explicit legal and technical review later permits a safe reference-only representation.

### 21.5 Portable projections

#### World folder to `.mcworld`

- Package the world’s required files at the archive root according to Bedrock expectations.
- Include embedded world packs.
- Validate expected world metadata and archive readability.
- Record the source game version.

#### Resource/behavior pack to `.mcpack`

- Require a valid `manifest.json` and supported pack classification.
- Preserve UUID/version/dependency metadata.
- Validate archive root shape.

#### Related packs to `.mcaddon`

- Only group packs when dependency/relationship evidence is clear.
- Retain individual `.mcpack` files even when a `.mcaddon` projection is emitted.
- Treat multiple-world `.mcaddon` behavior as an acceptance-test question, not an assumption.

#### Editor/project types

Recognize `.mcproject`, `.mctemplate`, and `.mcworld` distinctions. Preserve editor extensions only in representations that support them. Record known loss when exporting an editor project to a world form.

### 21.6 Target behavior

#### Windows target

- Prefer exact raw restore for fidelity.
- Offer native import as a lower-risk alternative for selected worlds/packs.
- Require Minecraft to be closed for direct restore.

#### Android target

- Do not claim general direct private-tree access.
- Import from `.gpb` through generated standard Bedrock files.
- Support opening bundles from SAF/document providers.
- Support user-selected exported `.mcworld`/`.mcpack` files as backup inputs.

#### iOS/iPadOS target

- Do not claim private-sandbox access.
- Use Files/document picker and security-scoped URLs.
- Hand standard files to Minecraft.
- Support user-selected exported files as backup inputs.

#### Console target

- Show a guided Realms/account flow where applicable.
- No direct restore in MVP.

### 21.7 Version policy

- Record source game version and plugin-observed format versions.
- Allow same/newer-target restore with warnings defined by evidence.
- Do not promise downgrade compatibility.
- Reject or strongly warn when a target is older than the recorded source.
- Validate add-on manifest version/API compatibility where possible.

### 21.8 Marketplace/account content

Microsoft accounts are the authority for purchases and other account-managed content. GameCarry records a reference and guidance; it does not copy protected content as a way to bypass entitlement checks.

### 21.9 Minecraft branding/legal posture

- The public product name must not use “Minecraft” as its dominant name.
- Add the required unofficial-product disclaimer in the Minecraft plugin UI/docs.
- Do not ship Mojang logos/assets without permission.
- Do not redistribute the game or alterations of game files.

---

## 22. Cloud and destination providers

### 22.1 Provider interface

```haxe
interface BackupStore {
  function capabilities():BackupStoreCapabilities;
  function chooseRead():Promise<StoreObjectRef>;
  function chooseWrite(suggestedName:String):Promise<StoreWriteTarget>;
  function stat(ref:StoreObjectRef):Promise<StoreObjectStat>;
  function openRead(ref:StoreObjectRef):Promise<StoreReadSession>;
  function beginWrite(target:StoreWriteTarget, metadata:StoreMetadata):Promise<StoreWriteSession>;
  function resumeWrite(state:ResumableWriteState):Promise<StoreWriteSession>;
}
```

### 22.2 MVP: local and document providers

- Desktop local filesystem picker.
- Desktop synced folders work as ordinary local destinations.
- Android SAF can expose local and cloud document providers through the system picker.
- iOS Files can expose on-device, iCloud, external, SMB, and installed third-party providers.

This is the fastest path to useful Dropbox/Drive behavior without immediately owning two OAuth implementations.

### 22.3 Direct Google Drive provider

Add after core bundle verification and cancellation are stable.

Requirements:

- OAuth authorization-code flow with PKCE for installed apps.
- Least-privilege Drive scope appropriate to app-created/user-selected files.
- Resumable upload by default for bundles over 5 MB and for mobile/network-interruption scenarios.
- Persist resumable session state without persisting access tokens in plaintext.
- Chunk sizes honoring Drive’s 256 KiB multiple rule except the final chunk.
- Resume/query status after interruption.
- Verify provider metadata plus local bundle digest after upload/download.

### 22.4 Direct Dropbox provider

Requirements:

- OAuth code flow with PKCE in public clients.
- App-folder access unless a real use case requires broader access.
- Upload sessions for large files.
- Chunked/resumable state and explicit commit.
- Respect request and session limits from the current Dropbox API.
- Verify downloaded content against the bundle digest.

### 22.5 Credential storage

- Electron: store refresh tokens only through an OS-backed credential/key protection adapter.
- Mobile: store refresh tokens through platform secure storage/keychain/keystore.
- Never include provider tokens in `.gpb`, logs, crash reports, receipts, or LLM prompts.

---

## 23. Whole-game portability policy

Whole-game capture is not one generic switch. A plugin declares one of:

```text
Forbidden
InstallRecipeOnly
UserOwnedCopyAllowedSamePlatform
PortableDistributionKnown
```

Default is `Forbidden`.

### 23.1 Minecraft policy

`InstallRecipeOnly`:

- record edition/channel/version where discoverable;
- record official store/launcher identity;
- instruct the user to reinstall through the official source;
- restore only supported user data afterward.

### 23.2 General game policy

A same-platform portable installation may be implemented only when:

- the plugin documents why copying is licensed and technically supported;
- no DRM or anti-cheat bypass is involved;
- platform/architecture/runtime prerequisites are recorded;
- registry/services/drivers are either unnecessary or restored through safe, reviewed built-in capabilities;
- secrets and machine-bound credentials are excluded;
- the target user still owns a valid license when required.

For store-managed games, prefer an install recipe plus data backup.

---

## 24. User experience

### 24.1 Desktop screens

1. **Home / detected games**
   - installations, edition/version, last backup, warnings.
2. **Inventory**
   - artifact groups, sizes, portability badges, exclusions.
3. **Backup plan**
   - destination, target profiles, estimated size, game-closed check.
4. **Progress**
   - current artifact, bytes, rate, warnings, cancellation.
5. **Bundle inspector**
   - integrity, source, contents, compatibility, receipt.
6. **Restore plan**
   - target, conflicts, rollback size, chosen policy.
7. **History**
   - local operation receipts and bundle references.
8. **Plugins**
   - installed/trust/version/capabilities; developer mode.
9. **Settings**
   - defaults, temporary storage, retention, cloud accounts, diagnostics.

### 24.2 Mobile screens

1. Open/import `.gpb`.
2. Bundle verification.
3. Portable items list.
4. Sequential Minecraft import queue.
5. Per-item handoff/confirmation status.
6. Save a newly created bundle to Files/document provider.
7. Provider accounts in later direct-cloud milestone.

### 24.3 Language rules

Use precise outcomes:

- “Verified bundle” means all manifest hashes passed.
- “Restored and verified” means GameCarry directly applied and re-read the target.
- “Sent to Minecraft” means an external handoff was initiated.
- “User confirmed import” is not equivalent to direct verification.
- “Account-managed” means sign-in/redownload is the authority.

---

## 25. Functional requirements

### Core

- **FR-001** The engine shall load only plugins compatible with the current schema/engine major versions.
- **FR-002** The engine shall discover installations through plugin-declared, capability-scoped detectors.
- **FR-003** The engine shall produce an inventory without reading full payload bytes when metadata is sufficient.
- **FR-004** Every artifact shall have an explicit portability and sensitivity class.
- **FR-005** Unknown classifications shall block default backup until resolved or explicitly excluded.
- **FR-006** The engine shall produce immutable backup and restore plans with stable digests.
- **FR-007** Effects shall execute only from a validated plan.
- **FR-008** Every operation shall produce a versioned receipt.

### Bundle

- **FR-020** The engine shall create a single `.gpb` using streaming ZIP64.
- **FR-021** The bundle shall contain a versioned manifest and per-entry SHA-256.
- **FR-022** The engine shall verify the finished bundle before finalizing it.
- **FR-023** Cancelled or failed creation shall not leave a final-success filename.
- **FR-024** The inspector shall verify bundles without requiring the source game.
- **FR-025** The extractor shall reject path traversal, unsafe links, collisions, and configured resource-limit violations.
- **FR-026** The bundle shall distinguish raw payloads from portable projections.

### Restore

- **FR-040** Direct restore shall require a generated compatibility report.
- **FR-041** Direct restore shall detect conflicts before mutation.
- **FR-042** Direct restore shall stage changes and create rollback evidence.
- **FR-043** Direct restore shall verify the target after commit.
- **FR-044** Failed commit/verification shall trigger rollback where the platform permits.
- **FR-045** The UI shall never silently overwrite existing game data.

### Minecraft

- **FR-060** The Windows plugin shall detect the documented release `com.mojang` path.
- **FR-061** The plugin shall enumerate worlds and known pack roots.
- **FR-062** A world shall remain a coherent artifact with its embedded packs.
- **FR-063** The plugin shall generate and validate `.mcworld` projections.
- **FR-064** The plugin shall generate and validate supported `.mcpack` projections.
- **FR-065** The plugin shall not copy credentials, game binaries, or protected/account-managed content by default.
- **FR-066** Mobile apps shall open standard portable projections through OS handoff.
- **FR-067** The plugin shall record source game version and target warnings.

### Platform/cloud

- **FR-080** Desktop shall save/open bundles from local filesystem paths selected by the user.
- **FR-081** Mobile shall save/open bundles using system document-provider flows.
- **FR-082** Direct Drive/Dropbox providers shall support resumable operations.
- **FR-083** OAuth tokens shall be stored through secure platform storage.
- **FR-084** Cloud upload completion shall not substitute for bundle verification.

### Plugin authoring

- **FR-100** The CLI shall validate a plugin against the versioned schema.
- **FR-101** The CLI shall run plugin fixtures without access to real game data.
- **FR-102** The CLI shall support a no-write dry run against a live installation.
- **FR-103** Generated candidate plugins shall default to dry-run-only trust.
- **FR-104** Plugin capability requests shall be visible before installation/promotion.

---

## 26. Nonfunctional requirements

### Reliability

- **NFR-001** No operation may report success before verification appropriate to its mechanism.
- **NFR-002** Direct restore must be recoverable from process crash at every commit phase.
- **NFR-003** Bundle creation and restore must be deterministic for the same fixture, excluding explicitly variable metadata.

### Performance

- **NFR-010** Peak JavaScript heap must not scale with total bundle size.
- **NFR-011** Default chunking must support multi-gigabyte bundles.
- **NFR-012** Hashing/archive work must not block Electron renderer responsiveness.
- **NFR-013** Progress must be monotonic and cancellation responsive.

### Security

- **NFR-020** Electron renderer remains sandboxed with context isolation.
- **NFR-021** Untrusted archive parsing/extraction runs outside the renderer and is resource-limited.
- **NFR-022** Dynamic plugins receive only declared host capabilities.
- **NFR-023** Logs and receipts are secret-redacted.
- **NFR-024** No custom cryptography.

### Portability

- **NFR-030** Core plans/codecs compile and run in Node/Electron and Expo JavaScript environments.
- **NFR-031** Platform-specific code is isolated behind typed ports.
- **NFR-032** The archive schema is independent of the UI shell.

### Maintainability

- **NFR-040** Haxe-authored packages pass Haxe tests and strict TypeScript consumer checks.
- **NFR-041** Generated output is deterministic and source-mapped.
- **NFR-042** Every plugin ships synthetic fixtures and negative cases.
- **NFR-043** Product-specific framework glue does not enter Genes without the Genes change gate.

---

## 27. Security and threat model

### 27.1 Primary threats

- Malicious `.gpb` or `.gcp` archives.
- Path traversal/Zip Slip.
- Zip bombs and decompression resource exhaustion.
- Symlink/hardlink escape.
- Case-insensitive and Unicode-normalization collisions.
- Tampered manifests or payloads.
- Restoring into the wrong game/edition/version.
- Backup while the game is writing.
- Plugin overreach.
- OAuth token leakage.
- LLM-generated broad globs collecting secrets.
- Renderer compromise reaching Node/native APIs.
- Partial restore after crash or power loss.

### 27.2 Required controls

- Canonical path containment after platform normalization.
- Entry-count/size/ratio limits before extraction.
- No links/special files by default.
- SHA-256 verification.
- Capability-scoped plugin host.
- Renderer isolation and narrow preload surface.
- Utility/native process for heavy/untrusted archive work.
- Quiescence checks and source-change detection.
- Staging, rollback journal, and post-commit verification.
- Least-privilege OAuth scopes and PKCE.
- Secure token storage.
- Prompt/probe redaction.
- Security fixtures in CI.

### 27.3 LLM safety rule

An LLM may propose paths, rules, transforms, and tests. It may not decide trust, silently expand permissions, disable exclusions, or execute writes. Every generated path must remain rooted in a host-granted location and pass deterministic policy checks.

---

## 28. Local catalog and operation history

Use versioned atomic JSON documents for the MVP rather than introducing two SQLite implementations before they are needed.

Store:

- installed plugin metadata and trust;
- known installations and nonsecret detection evidence;
- operation receipts;
- resumable cloud-session references;
- bundle history references;
- settings.

Do not store backup payloads in the catalog. Do not store OAuth tokens in catalog JSON. Add SQLite only when search/history scale or concurrency creates a concrete requirement.

---

## 29. CLI

The CLI is a first-class implementation and automation surface.

```text
gamecarry doctor
gamecarry games scan
gamecarry inventory --game minecraft-bedrock
gamecarry backup plan --installation <id> --target windows,android,ios
gamecarry backup run --plan <file> --output <bundle.gpb>
gamecarry bundle inspect <bundle.gpb>
gamecarry bundle verify <bundle.gpb>
gamecarry restore plan <bundle.gpb> --installation <id>
gamecarry restore run --plan <file>
gamecarry plugin init
gamecarry plugin validate <plugin-dir-or.gcp>
gamecarry plugin test <plugin-dir-or.gcp>
gamecarry plugin dry-run <plugin> --installation <id>
```

All mutating commands support `--json` receipts and explicit noninteractive conflict policies. There is no implicit overwrite flag.

---

## 30. Build and toolchain

### 30.1 Workspace

- pnpm workspaces.
- Exact dependency lockfile committed.
- Lix for Haxe dependencies with committed `haxe_libraries` descriptors.
- Genes pinned to an exact release/commit.
- Node build version pinned through a standard version file/tool.
- Expo and Electron versions pinned; upgrades get dedicated Beads.

### 30.2 Generated artifacts

- Haxe source is authoritative for shared packages.
- Generated TypeScript is built into ignored/staged output directories as appropriate.
- Release packages contain generated JS, source maps, declarations, and required schema assets.
- CI regenerates twice and checks determinism for core contracts/fixtures.

### 30.3 Thin native/config wrappers

It is acceptable to keep small TypeScript files for:

- Expo Router route conventions;
- Electron Forge/Vite configuration;
- app entrypoints;
- native-module registration;
- package export maps;
- exact interop cases that are genuinely clearer than a Haxe macro.

These files should import Haxe-generated modules rather than reimplement domain behavior.

---

## 31. Testing strategy

### 31.1 Contract-first test pyramid

1. Haxe unit tests for domain/plans/policies.
2. Strict TypeScript compilation against real package declarations.
3. Generated output snapshots only where they protect semantics.
4. Runtime tests in Node.
5. Plugin fixture tests using synthetic trees.
6. Archive adversarial tests.
7. Electron integration/E2E.
8. Expo file/document/share adapter conformance tests.
9. Swift/Kotlin tests only for any capability that graduates into a local Expo Module.
10. Mobile black-box smoke flows.
11. Manual Minecraft compatibility matrix for release candidates.

### 31.2 Required fixture families

- Minimal valid world.
- World with embedded resource/behavior packs.
- Multiple worlds with duplicate names.
- Resource pack and behavior pack pair.
- Invalid/missing `manifest.json`.
- Source changed during backup.
- Destination conflict.
- Cancel at every transaction phase.
- Out-of-space simulation.
- Corrupt central directory.
- Hash mismatch.
- Absolute/traversal/UNC/drive paths.
- Symlink and special-file entries.
- Unicode/case collisions.
- Zip bomb/resource-limit cases.
- Plugin asks for undeclared capability.
- Incompatible schema/plugin major version.

Fixtures must not contain copyrighted Mojang assets.

### 31.3 Minecraft acceptance matrix

At minimum:

- Windows release installation detection.
- No-installation result.
- Multiple user/profile candidates if applicable.
- Backup and exact restore of synthetic world tree.
- `.mcworld` opens/imports in a current Windows Bedrock release.
- `.mcworld` handoff on one supported Android device.
- `.mcworld` handoff on one supported iOS device.
- Pack import cases.
- Newer-to-older version warning.
- Game-running block.
- Existing-world conflict with keep-both and replace/rollback.

### 31.4 Genes downstream gates

Create a dedicated downstream acceptance package that proves:

- Haxe → strict TS/TSX under the product’s pinned Genes version;
- Electron `electron/main`, `electron/renderer`, and `electron/common` imports;
- preload/main/utility process entrypoints;
- Expo/React Native imports under Metro;
- React Native component prop typing through HXX or curated facades;
- platform-specific adapter resolution;
- typed arrays/binary boundary contracts;
- source maps in Node and mobile development builds;
- deterministic output.

Do not modify Genes until one of these fixtures actually fails for a compiler-owned reason.

---

## 32. CI and release gates

### Every pull request

- formatting/linting;
- Haxe compile;
- strict TypeScript compile;
- core unit tests;
- plugin schema validation;
- synthetic Minecraft fixtures;
- archive adversarial tests;
- secret scan;
- dependency vulnerability scan;
- generated-artifact determinism;
- Beads/agent-guide checks.

### Main/release candidate

- packaged Electron smoke on supported desktop OS matrix;
- Windows Minecraft manual/automated fixture acceptance;
- Expo prebuild clean regeneration;
- `expo-doctor` or current equivalent;
- Expo file/document/share adapter tests and, if present, Swift/Kotlin local-module tests;
- Android/iOS development-build smoke;
- signed/notarized package checks when release infrastructure exists;
- independent exact-commit review for restore/security changes.

### Release blocking classes

- Any data loss/corruption possibility.
- Restore without rollback evidence.
- Archive extraction escape.
- Secret leakage.
- False “verified/restored” status.
- Plugin capability bypass.
- Unreviewed crypto.

---

## 33. Milestones

### Milestone 0 — architecture and downstream bootstrap

- Create new repo and Beads database.
- Pin Genes/Lix/Node/pnpm.
- Establish package boundaries.
- Prove Haxe → strict TS in Node and minimal React surfaces.
- Write executable schemas for plan/receipt/plugin/bundle.

**Exit:** a deterministic CLI `doctor` command and contract tests run in CI.

### Milestone 1 — safe bundle engine and Windows Bedrock CLI

- Plugin planner.
- Safe streaming ZIP64 creation/inspection/extraction.
- Integrity manifest.
- Transaction/rollback engine.
- Windows Bedrock discovery and synthetic inventory.
- Local backup/verify/restore through CLI.

**Exit:** synthetic Bedrock data can be backed up, bundle-verified, restored, and rollback-tested with no UI.

### Milestone 2 — real Minecraft portable projections and Electron desktop

- Owner-provided redacted inventory research.
- `.mcworld`/`.mcpack` generation and validation.
- Electron utility-process integration.
- Desktop inventory/backup/inspect/restore UI.
- Real Windows release acceptance.

**Exit:** a signed/dev desktop build backs up and restores supported local Bedrock content and produces mobile-import artifacts.

### Milestone 3 — Expo mobile import assistant

- Expo app and typed mobile I/O adapter over standard Expo modules.
- A safe large-file/archive capability spike; create a local Expo Module only if its acceptance evidence requires one.
- Open/verify `.gpb` from Files/SAF.
- Extract and hand off `.mcworld`/packs.
- Item queue and honest receipts.
- Save bundles to document providers.

**Exit:** one tested Android and one tested iOS device can open a desktop-created bundle and import at least a world through Minecraft’s standard file flow.

### Milestone 4 — cloud automation and encryption

- Encryption decision/review.
- Direct Drive and Dropbox providers.
- Resumable upload/download.
- Secure token storage.
- Interruption/resume tests.

**Exit:** encrypted or explicitly approved plaintext bundles can resume cloud transfer and verify after round trip.

### Milestone 5 — plugin workbench and second game

- Candidate-plugin generator workflow.
- Redacted probes.
- Signed/developer plugin packaging.
- Implement a second file-based game.
- Reassess extraction of generic platform packages from GameCarry.

**Exit:** the plugin architecture proves it is not Minecraft-specific.

### Milestone 6 — install recipes and selective whole-game portability

- Store/launcher recipe model.
- First explicitly permitted DRM-free same-platform portable-install plugin.
- Legal/technical gates.

**Exit:** whole-game mode exists only where supported and never bypasses platform controls.

---

## 34. Beads operating model

Beads is the live task authority. The PRD is the design baseline, not a parallel checklist.

At repository bootstrap:

```sh
bd init --prefix gc
bd setup codex
bd prime
```

Codex must:

1. run `bd prime` and `bd ready --json` at the start of a work session;
2. claim one unblocked Bead atomically;
3. create executable acceptance evidence before implementation;
4. follow RED → GREEN → REFACTOR;
5. add newly discovered work as linked Beads rather than silently expanding scope;
6. close only with test/receipt/commit evidence;
7. use P0 only for security, data-loss, corruption, broken-build, or release-containment work;
8. never treat `.beads/issues.jsonl` as the operational database or backup;
9. never run destructive Beads reinitialization in an existing project;
10. keep Genes issues in the Genes repository and link them from the GameCarry task context.

The companion `gamecarry-beads-seed-plan.md` contains the proposed graph.

---

## 35. Codex implementation protocol

### 35.1 First session

Codex must not begin with Electron screens.

1. Read this PRD and the Beads seed plan.
2. Inspect the actual Genes checkout/release being consumed.
3. Initialize the new repo and Beads safely.
4. Create/claim the bootstrap Bead.
5. Implement the smallest Haxe package that emits strict TypeScript and a Node CLI `doctor` result.
6. Add deterministic CI.
7. Seed only the immediate milestone plus parent epics; do not create hundreds of speculative tasks if Beads can create them just in time from the durable plan.

### 35.2 Per-Bead loop

1. Restate acceptance criteria in the Bead.
2. Add a failing test/fixture.
3. Implement the smallest correct change.
4. Refactor with tests green.
5. Run focused tests.
6. Run changed-scope tests.
7. Run the clean full gate appropriate to the change.
8. Review generated TypeScript where Haxe/Genes boundaries changed.
9. Request independent review for restore, archive, plugin trust, or security changes.
10. Record evidence and close the Bead.

### 35.3 Genes escalation loop

1. Reproduce in GameCarry downstream fixture.
2. Reduce to package-neutral fixture.
3. Open a Genes Bead with exact evidence.
4. Implement generic Genes fix in a separate worktree/review loop.
5. Land/pin the fixed Genes revision.
6. Remove any GameCarry workaround.
7. Re-run downstream acceptance.

---

## 36. Decisions recorded now

| Decision | Status | Rationale |
|---|---|---|
| Electron + Expo | Accepted | Best fit for Haxe-generated TS plus Node desktop and native mobile APIs |
| New downstream repo | Accepted | Preserves Genes boundaries and gives honest consumer pressure |
| CLI before GUI | Accepted | Makes core deterministic, testable, and useful to plugin authors |
| `.gpb` is ZIP64 v1 | Accepted | One portable file with streaming support and standard inspectability |
| Raw + portable projections | Accepted | Maximizes fidelity and cross-device usefulness |
| Declarative dynamic plugins | Accepted | Allows LLM generation without arbitrary code execution |
| Direct mobile private-tree backup | Rejected as baseline | OS sandbox restrictions make it unreliable/unavailable |
| Minecraft game-binary capture | Rejected | Legal/platform constraint; use reinstall recipe |
| Document providers before direct cloud APIs | Accepted | Delivers local/Drive/Dropbox-adjacent utility with less risk |
| Platform packages in Genes immediately | Rejected | Start product-local; extract after stable second consumer |
| One universal UI technology | Deferred | Share semantics first; evaluate React Native Web later |

---

## 37. Open decisions requiring later owner disposition

These do not block Milestones 0–1 unless stated.

1. Final public product name and package namespace.
2. Open-source license and whether a signed public plugin catalog is planned.
3. Minimum supported Windows/Android/iOS versions.
4. Whether development packs are default-on or an advanced opt-in.
5. Default cloud encryption posture and recovery UX.
6. Whether direct cloud integration uses app-folder-only access.
7. Plugin signing root/governance.
8. Whether operation receipts may contain opt-in anonymous diagnostics.
9. The second game used to validate plugin generality.
10. Whether React Native Web is worth adopting after both UIs exist.
11. Whether a Tauri desktop shell is useful after the engine stabilizes.

Codex should create Beads marked for human decision when implementation reaches these gates; it should not guess silently.

---

## 38. MVP definition of done

The MVP is done only when all are true:

- A current Windows Minecraft Bedrock release installation is detected through a reviewed plugin.
- The app presents a truthful inventory and compatibility report.
- Supported worlds and packs can be backed up to one `.gpb` without whole-file memory buffering.
- The finished bundle passes an independent streaming integrity verification.
- The same bundle can be restored to a compatible Windows installation with conflict handling, rollback, and post-restore verification.
- At least one world has a validated `.mcworld` projection.
- An Android development/release build and an iOS development/release build can open the `.gpb`, verify it, and hand the world projection to Minecraft.
- The mobile UI says “sent to Minecraft” until the user confirms import; it does not lie about direct verification.
- Local/document-provider save and open flows work.
- No credentials, game binaries, or protected account-managed content are included by default.
- Malicious archive and plugin fixtures cannot escape capability/staging boundaries.
- Core Haxe packages pass Haxe tests, strict TypeScript checks, runtime tests, and deterministic generation checks.
- Electron renderer security defaults are preserved.
- Beads contains the completed evidence trail.
- An independent exact-commit review approves archive extraction and restore transaction code.

---

## 39. Research basis

The architecture and feasibility boundaries were checked against current official documentation as of July 27, 2026:

- Microsoft Learn, Minecraft Bedrock add-on setup and current Windows `com.mojang` path:
  https://learn.microsoft.com/en-us/minecraft/creator/documents/gettingstarted?view=minecraft-bedrock-stable
- Microsoft Learn, Bedrock file extensions:
  https://learn.microsoft.com/en-us/minecraft/creator/documents/minecraftfileextensions?view=minecraft-bedrock-stable
- Minecraft usage guidelines:
  https://www.minecraft.net/en-us/usage-guidelines
- Android app-specific storage/scoped-storage limits:
  https://developer.android.com/training/data-storage/app-specific
- Android Storage Access Framework and `Android/data` restrictions:
  https://developer.android.com/training/data-storage/shared/documents-files
- Apple Files capabilities:
  https://apps.apple.com/us/app/files/id1232058109
- Electron process model and utility process:
  https://www.electronjs.org/docs/latest/tutorial/process-model
- Electron security guidance:
  https://www.electronjs.org/docs/latest/tutorial/security
- Expo monorepos, FileSystem streams/FileHandle, document picking, sharing, and optional native modules:
  https://docs.expo.dev/guides/monorepos/
  https://docs.expo.dev/versions/latest/sdk/filesystem/
  https://docs.expo.dev/versions/latest/sdk/document-picker/
  https://docs.expo.dev/versions/latest/sdk/sharing/
  https://docs.expo.dev/more/create-expo-module/
- Expo authentication/development-build requirement for OAuth redirects:
  https://docs.expo.dev/guides/authentication/
- Google Drive resumable uploads:
  https://developers.google.com/workspace/drive/api/guides/manage-uploads
- Dropbox OAuth and upload sessions:
  https://developers.dropbox.com/oauth-guide
  https://developers.dropbox.com/dbx-performance-guide
- Beads current workflow:
  https://github.com/gastownhall/beads
- Archive path traversal background:
  https://cwe.mitre.org/data/definitions/23.html

---

## 40. Final implementation directive

Start with a **Haxe-authored, Genes-compiled headless engine and Windows Minecraft Bedrock plugin**, not with cross-platform UI polish. Make backup and restore plans explicit, make every effect transactional, and make every result honest. Once the CLI can safely create, verify, and restore a synthetic `.gpb`, place Electron and Expo around the same contracts. Treat every mobile limitation as a capability fact, not as a reason to fake portability, and treat every genuine downstream compiler problem as an opportunity to improve Genes generically.
