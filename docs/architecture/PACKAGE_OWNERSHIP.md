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

| Area                            | Initial home                              | Owns                                                                                                  | Must not own                                                                      |
| ------------------------------- | ----------------------------------------- | ----------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------- |
| Versioned cross-shell contracts | `packages/contracts-hx`                   | Wire types, codecs, stable errors, schema-version policy                                              | Electron/Expo objects, raw host paths, provider SDK clients                       |
| Domain and policy               | future `packages/domain-hx`               | Artifact/install identities, portability, sensitivity, compatibility, failure states                  | Filesystem calls or UI framework state                                            |
| Engine/use cases                | future `packages/engine-hx`               | Inventory, plan validation, backup/verify/restore state machines, receipts                            | Ambient OS authority or shell lifecycle                                           |
| Plugin SDK/compiler             | future `packages/plugin-sdk-hx`           | Declarative schema, capability requests, rule compilation, trust-independent validation               | Downloaded executable code or capability grants                                   |
| First-party game plugins        | future game-specific Haxe packages        | Game-owned locators/rules/transforms/fixtures                                                         | Generic archive/storage behavior or framework APIs                                |
| UI models                       | future `packages/ui-model-hx`             | Typed commands, view state, progress/conflict models                                                  | Node/native effects                                                               |
| Node adapter                    | future `packages/platform-node`           | Filesystem/process/crypto facts behind core ports                                                     | Product policy or renderer API                                                    |
| Electron adapter                | future `packages/platform-electron`       | Main/preload/utility integration and typed RPC implementation                                         | Backup semantics in renderer/preload                                              |
| Expo adapter                    | future `packages/platform-expo`           | Document/FileSystem/Sharing/SecureStore/AuthSession facts behind opaque handles                       | Manufactured private paths or core planning                                       |
| Optional local Expo module      | `native/expo-gamecarry-io` only after ADR | Narrow measured native capability and conformance tests                                               | General engine, plugin execution, unbounded filesystem API                        |
| CLI app                         | `apps/cli`                                | Argument parsing, rendering typed results, process exit mapping                                       | A second implementation of validation/planning                                    |
| Desktop/mobile apps             | future `apps/desktop`, `apps/mobile`      | Shell composition, navigation, presentation, lifecycle                                                | Semantic shortcuts around engine policy                                           |
| Genes compiler                  | separate `genes-ts` repository            | Generic Haxe → TS/JS lowering, imports/bindings, declarations, maps, deterministic compiler lifecycle | GameCarry, Minecraft, Electron flow, Expo flow, archive, cloud, or product policy |
| Haxe                            | upstream Haxe project                     | Language typing/macros/compiler phases and shared/target stdlib semantics                             | Product-local behavior                                                            |
| Dependency forks                | `fullofcaffeine/*` maintained forks       | Focused release-line compatibility deltas                                                             | GameCarry-specific APIs disguised as upstream library behavior                    |

Directories are created only when their Bead needs them. This map is an
ownership contract, not a requirement to scaffold every future package now.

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

- exact Electron main/preload/renderer/utility APIs;
- context-bridge and package-entrypoint wiring;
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
