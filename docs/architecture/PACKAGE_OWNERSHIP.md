# Package and authority ownership

This map answers two questions before code is added:

1. Which layer owns the meaning of this behavior?
2. Which layer is allowed to perform the effect?

Types may cross layers; authority does not cross merely because two values are
both represented as strings or TypeScript objects.

A **capability handle** is an opaque value created by a trusted host adapter
that permits one bounded operation, such as reading beneath one user-granted
root. Shared code may pass the handle back to that adapter but cannot construct
one from a path string.

## Dependency direction

```text
apps (CLI / Electron / Expo)
        |
        v
application use cases and UI models (Haxe)
        |
        v
domain / plans / policy / codecs / plugin compiler (Haxe)
        |
        v
capability ports (Haxe interfaces and opaque handles)
        |
        v
product-local TypeScript or native adapters
        |
        v
Node / Electron / Expo / Swift / Kotlin / provider APIs
```

Dependencies point down this diagram. Platform adapters implement core ports;
core packages do not import Electron, Expo, Node filesystem, Swift, Kotlin, or
provider SDK types.

## Ownership table

| Area                            | Initial home                                                                         | Owns                                                                                                                                       | Must not own                                                                                            |
| ------------------------------- | ------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------- |
| Versioned cross-shell contracts | `packages/contracts-hx`                                                              | Wire types, codecs, stable errors, schema-version policy                                                                                   | Electron/Expo objects, raw host paths, provider SDK clients                                             |
| Domain and policy               | future `packages/domain-hx`                                                          | Artifact/install identities, portability, sensitivity, compatibility, failure states                                                       | Filesystem calls or UI framework state                                                                  |
| Engine/use cases                | `packages/engine-hx`                                                                 | Strict plan snapshots, request-local grant binding, narrow session lifecycle, future backup/verify/restore state machines, effect receipts | Ambient OS authority, native paths, credentials, or shell lifecycle                                     |
| Contained tree helper           | `packages/native-tree-helper`                                                        | Product-neutral envelopes, closed payloads, fixed Node launch, and, after native proof, one root-bound directory session                   | Product policy, plugin IDs, arbitrary paths or commands, writes, or support claims                      |
| Plugin SDK/compiler             | future `packages/plugin-sdk-hx`                                                      | Declarative schema, capability requests, rule compilation, trust-independent validation                                                    | Downloaded executable code or capability grants                                                         |
| First-party game plugins        | `packages/minecraft-bedrock-hx` and future game-specific Haxe packages               | Game-owned locators, discovery interpretation, rules, transforms, and fixtures                                                             | Generic archive/storage behavior, native host access, or framework APIs                                 |
| UI models                       | future `packages/ui-model-hx`                                                        | Typed commands, view state, progress/conflict models                                                                                       | Node/native effects                                                                                     |
| Node adapter                    | `packages/platform-node`                                                             | Filesystem/process/crypto facts behind core ports and fixed-executable contained-tree transport                                            | Product policy, renderer API, executable selection, shell access, or native-path publication            |
| Electron Haxe library           | independent private `electron-hx`; local incubator in `packages/electron-hx`         | Exact product-neutral Electron context-bridge and IPC externs with focused conformance fixtures                                            | GameCarry bridge names, channels, commands, codecs, policy, lifecycle, or a universal desktop API       |
| React Native Haxe library       | independent private `react-native-hx`; local incubator in `packages/react-native-hx` | Exact native components, events, accessibility roles, and style subset proven by the mobile screen                                         | GameCarry copy, navigation, handoff policy, or a universal native/web component tree                    |
| Expo Haxe incubator             | `packages/expo-hx`                                                                   | Exact Expo root registration and strict declaration compatibility proven by the mobile app                                                 | GameCarry app configuration, navigation, policy, or replacement of Expo host behavior                   |
| Electron adapter                | future `packages/platform-electron`                                                  | Main/utility integration and typed command implementation                                                                                  | Backup semantics in renderer/preload or APIs already owned by `packages/electron-hx`                    |
| Expo adapter                    | future `packages/platform-expo`                                                      | Document/FileSystem/Sharing/SecureStore/AuthSession facts behind opaque handles                                                            | Manufactured private paths or core planning                                                             |
| Optional local Expo module      | `native/expo-gamecarry-io` only after ADR                                            | Narrow measured native capability and conformance tests                                                                                    | General engine, plugin execution, unbounded filesystem API                                              |
| CLI app                         | `apps/cli`                                                                           | Argument parsing, rendering typed results, process exit mapping                                                                            | A second implementation of validation/planning                                                          |
| Shared visual tokens            | `packages/design-tokens`                                                             | Semantic CSS values proven by both web surfaces                                                                                            | Page composition, product state, framework behavior, or a universal native/web component                |
| Desktop/mobile apps             | `apps/desktop`, `apps/mobile`                                                        | Shell composition, navigation, presentation, lifecycle, and product-specific bridge policy                                                 | Semantic shortcuts around engine policy or product-neutral host APIs                                    |
| Public web landing              | `apps/web-landing`                                                                   | Static product explanation, documentation entry, download links, optional client islands                                                   | Account authority, local game detection, backup, or restore                                             |
| Signed-in cloud companion       | future `apps/web-cloud`                                                              | Profile, subscription/storage presentation, first-party cloud catalog, receipts, explicit downloads                                        | Pretending browser access grants local filesystem/game authority                                        |
| Cloud HTTP host                 | future `apps/cloud-api`                                                              | Hono mounting, auth transport, request limits/IDs, safe logging, and official tRPC Fetch adaptation                                        | Procedure schemas, object authorization, storage policy, or tRPC protocol reimplementation              |
| Product-local auth contract     | `packages/cloud-auth-hx`                                                             | Verified-principal vocabulary, anonymous/authenticated narrowing, exact permission-policy types, safe outcomes                             | Credentials, sessions, provider/Hono/tRPC types, or resource ownership decisions                        |
| Better Auth host adapter        | `packages/cloud-auth-better-auth`                                                    | Better Auth/Hono mounting, credential-mode envelopes, verified-session decoding, safe rejection projection                                 | Password/session/OAuth/token engines, application permissions, or object ownership                      |
| Product-local RPC proof         | `packages/cloud-rpc-hx`                                                              | Two Haxe-owned procedures, schemas, handlers, native tRPC router projection, and typed Haxe client evidence                                | A published `hxrpc` framework, archive bytes, Hono policy, batching, or speculative adapters            |
| Cloud application use cases     | future focused Haxe cloud-service package                                            | Account-scoped catalogue/deletion policy, idempotency, truthful outcomes, and metadata/object-store ports                                  | Hono/tRPC transport, credentials, provider SDK objects, archive-byte transport, or local restore claims |
| Cloud persistence adapters      | future `packages/platform-cloud-*`                                                   | Database/object-store SDK facts, scoped transfers, provider errors, credentials                                                            | Cross-provider backup semantics or optimistic success claims                                            |
| User-selected storage adapters  | future `packages/storage-*`                                                          | Local/removable, Dropbox, Google Drive, and GameCarry Cloud implementations of the shared storage port                                     | Requiring a GameCarry subscription for provider-neutral engine behavior                                 |
| Genes compiler                  | separate `genes-ts` repository                                                       | Generic Haxe → TS/JS lowering, imports/bindings, declarations, maps, deterministic compiler lifecycle                                      | GameCarry, Minecraft, Electron flow, Expo flow, archive, cloud, or product policy                       |
| Haxe                            | upstream Haxe project                                                                | Language typing/macros/compiler phases and shared/target stdlib semantics                                                                  | Product-local behavior                                                                                  |
| Dependency forks                | `fullofcaffeine/*` maintained forks                                                  | Focused release-line compatibility deltas                                                                                                  | GameCarry-specific APIs disguised as upstream library behavior                                          |

Directories are created only when their Bead needs them. This map is an
ownership contract, not a requirement to scaffold every future package now. The
first implementations are local storage in `packages/platform-node` and Dropbox
semantics in `packages/storage-dropbox-hx`.

## What Haxe owns

Haxe-authored packages own semantic logic that must behave consistently across
Node/Electron and Expo JavaScript runtimes:

- versioned contracts and validation;
- domain models and exhaustive state machines;
- effect-free plans and plan validators;
- plugin manifest/compiler policy;
- bundle/receipt semantics;
- cloud protocol state that is independent of one SDK;
- redaction and capability request models; and
- UI/view models when sharing remains natural.

Haxe code receives platform facts through explicit interfaces and opaque
handles. A `String` containing `/Users/name` is not a filesystem capability.

## What TypeScript adapters own

Handwritten TypeScript is appropriate at JavaScript ecosystem boundaries:

- Electron main/renderer/utility APIs not yet modeled by a proved exact Haxe
  binding;
- package-entrypoint and lifecycle wiring that remains native host composition;
- Expo/React Native convention-owned route modules;
- npm SDK integration when an accurate Haxe facade would add no semantic value;
- conversion between host objects and Haxe-facing opaque handles; and
- performance-sensitive streaming that must stay within one JS/native API.

Adapters report capabilities and typed errors. They do not decide what a backup
should contain, whether a conflict is acceptable, or whether a partial operation
counts as success.

## What native adapters own

Swift/Kotlin is introduced only for a measured platform fact that supported Expo
APIs and vetted packages cannot provide safely. Native code owns the smallest
capability needed, such as bounded archive inspection or provider-URI lifetime
management. It has focused conformance tests and no generic plugin execution
surface.

## Product-local framework bindings

Electron, React Native, and Expo bindings start here because one consumer does
not prove a stable ecosystem abstraction. Keep them narrow and accurate. A
binding may be proposed for a separate Genes ecosystem package only when:

- a second real consumer exists;
- the surface is product-neutral;
- it has independent version/release needs; and
- extraction does not pull product policy into the compiler repository.

The independent `electron-hx` and `react-native-hx` libraries began under this
rule. Their local incubators remain for conformance until both planned consumers
pin the released replacements. `packages/expo-hx` still applies the rule as an
incubator. Each surface grows only when a real consumer needs another
product-neutral contract. Its fixtures must check Haxe types, strict generated
output, real host behavior, and fail-closed forms where the boundary can widen.

The desktop app owns `gamecarryDesktop`, channel names, request codecs, command
behavior, private source bindings, origin policy, and recovery. The app runs
bundle verification in one fresh utility process for each request.

`packages/electron-hx` owns only the exact `utilityProcess` and
`process.parentPort` APIs that this slice uses. The incubator must not copy
Electron's complete declaration file. Add an API only when a real slice uses and
tests it.

The current Expo package remains a private incubator. The independent Electron
and React Native libraries remain deliberately narrow seeds rather than complete
host-SDK mirrors. Electron, React Native, and Expo do not share one artificial
host abstraction.

## Optional GameCarry Cloud and web scope

The paid GameCarry Cloud service is one optional implementation of the same
provider-neutral storage boundary used for local/removable storage, Dropbox,
Google Drive, and future providers. Accounts and billing may authorize the
first-party provider; they do not authorize the engine generally and must not be
required for offline/local operation.

The initial cloud protocol publishes immutable verified `.gpb` bundles and
reconciles catalog entries explicitly. It does not promise live mutation or
automatic merging of game-world files. Archive bytes belong in object storage;
the database owns accounts, authorization, metadata, catalog state, quotas, and
durable transfer/publication receipts. Large transfers use short-lived, scoped
capabilities and final size/digest checks rather than JSON payloads.

The signed-in browser companion can manage first-party cloud content, profile,
subscription/storage state, receipts, and explicit downloads. It cannot infer
installed games or perform privileged local backup/restore. The public landing
surface remains usable without signing in.

Versioned Haxe contracts and codecs are the cross-platform wire authority. A
Hono host may adapt Web-Standards requests into those use cases, but a
TypeScript-only inferred router type is not the protocol shared with Haxe web,
Electron, Expo, or future non-JavaScript runtimes. A reusable Haxe RPC layer is
considered only after repeated evidence; ordinary HTTP/OpenAPI remains the
baseline comparison.

`packages/cloud-rpc-hx` is the deliberately product-local experiment behind that
decision. It uses the official tRPC 11.18.0 server/client runtimes and defines
only `archive.catalog` and `archive.delete`. Haxe owns their payload records,
bounded schemas, handler types, stable application errors, and typed client
facade. A narrow handwritten TypeScript layer owns only creation of the eager
native router value and the genuine `AppRouter = typeof appRouter` export. Hono
owns the Web Request host, transport authentication facts, admission limits,
cache/CORS/CSRF policy, and safe logging.

Every network value begins as `genes.ts.Unknown`. The Haxe schema validates
server input before a handler runs, validates server output before tRPC
serializes it, and validates official-client output before Haxe application code
receives it. Broad `Dynamic`, `any`, `AnyRouter`, duplicate Zod schemas, and
handwritten duplicate native-client interfaces fail the proof.

This package is not named or released as `hxrpc`. Reusable extraction waits for
a second real production consumer, one release cycle, one additive contract
evolution, a mechanical product-neutral diff, and an independent package need.
The long-term goal is a separately reusable Haxe-first `hxrpc` framework after
those facts exist. Keep product contracts, candidate neutral procedure/schema
seams, the tRPC runtime adapter, and Hono host policy in distinct modules so
later extraction can be mechanical rather than a redesign. The accepted boundary
and stop criteria live in
[`ADR 0007`](../decisions/0007-product-local-trpc-proof.md).

## Genes escalation criteria

Before opening Genes work, prove all of the following:

1. the failure reproduces in a small package-neutral Haxe/JS/TS fixture;
2. the needed semantic evidence exists in Haxe's typed input;
3. an accurate extern, facade, configuration, or product adapter is not the
   correct owner;
4. the fix belongs to a named Genes plan/emitter/dependency/type contract;
5. classic JavaScript behavior, TypeScript quality, imports, declarations,
   source maps, evaluation order, and cold/warm compilation are preserved as
   applicable;
6. positive and fail-closed negative compiler fixtures exist; and
7. GameCarry will pin only the reviewed merged commit through Lix.

GameCarry-specific names, diagnostic strings, generated text, source positions,
or framework snapshots are evidence for reduction, never compiler recognition
rules.

If the final typed tree lacks the destination/ownership fact needed to justify a
correction, stop. Do not infer semantics from a raw template string. Fix the
source owner, add an authenticated typed carrier, or leave the diagnostic
visible until a sound design exists.

## Authority vocabulary

Use these terms precisely in APIs and reviews:

- **request:** a manifest/plan says an operation may be needed;
- **policy approval:** the engine decides the requested operation is allowed;
- **grant/handle:** the host supplies a scoped value that can authorize an
  effect;
- **effect:** an adapter reads, writes, hashes, archives, launches, or contacts
  a provider;
- **observation:** evidence returned by the host after an effect;
- **receipt:** durable typed account of observed outcome and uncertainty.

A request is not a grant. A URI/path string is not a handle. Starting an effect
is not proof of success. A generated TypeScript type is not runtime validation.

## Review checklist

Before accepting a new package or dependency direction, ask:

1. Is the semantic owner named in the table above?
2. Does core code import a framework or platform type it should receive through
   a port?
3. Can untrusted data manufacture a value treated as authority?
4. Is policy duplicated in an adapter or UI?
5. Is a product workaround hiding a package-neutral Genes defect?
6. Has a speculative generic package been created without a second consumer?
7. Are errors and uncertainty mapped into typed results rather than exceptions
   or optimistic booleans?
