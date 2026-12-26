# Development guide

This guide is for people who build or change GameCarry. For what GameCarry is
and why it exists, read [the project README](../README.md). For what works
today, read [the status page](STATUS.md).

Most GameCarry code is written in Haxe. A compiler named Genes turns that Haxe
into strict TypeScript. Small handwritten TypeScript files connect the result to
Node, Electron, and Expo.

## Tour of the repository

The first product-owned application layer now lives in
[`packages/contracts-hx`](../packages/contracts-hx/README.md). It defines the
versioned, platform-neutral values shared by future shells, plugins, storage,
and restore code. Its JSON decoders reject malformed known fields and unknown
major versions while accepting compatible forward-minor extensions.

The first visible application seam lives in
[`apps/web-react-proof`](../apps/web-react-proof/README.md). Its React component
is authored in Haxe, emitted by Genes as strict TSX, bundled with Vite, and
tested through a real Chromium interaction. It deliberately proves typed
properties, events, hooks, null versus omitted values, and a direct Radix npm
component without introducing Electron privileges yet.

Run that renderer in development with:

```sh
pnpm dev:renderer
```

The command starts Vite only after Genes produces a complete candidate and
strict TypeScript accepts it. A bad edit leaves the previous accepted screen
running until the Haxe source is fixed.

The first desktop composition root lives in
[`apps/desktop`](../apps/desktop/README.md). It loads the same Haxe renderer in
a sandboxed Electron window. Haxe owns the renderer-visible status contract and
the exact `contextBridge` call. Handwritten TypeScript owns Electron lifecycle
and the private application protocol. This containment slice exposes no command
or filesystem authority.

Run the desktop shell with these commands. The first one builds the shared
packages; repeat it after you change one of them:

```sh
pnpm --filter @gamecarry/desktop build:dependencies
pnpm dev:desktop
```

The Expo development-build shell lives in
[`apps/mobile`](../apps/mobile/README.md). It uses generated Android and iOS
projects rather than committed native folders. Its first product screen is
authored in Haxe and compiled through Genes before Expo bundles it. The screen
explains the mobile backup handoff without claiming desktop filesystem access.

The focused [`react-native-hx`](../packages/react-native-hx/README.md) and
[`expo-hx`](../packages/expo-hx/README.md) packages contain only the neutral
host surface used by this screen. They remain private proving grounds for later
extraction and contain no GameCarry copy, routes, identifiers, or policy.

Start its Metro server for an installed GameCarry development build with:

```sh
pnpm dev:mobile
```

The separate public landing proof lives in
[`apps/web-landing`](../apps/web-landing/README.md). Haxe-authored React is
rendered to useful static HTML during the build, while the browser hydrates only
one small platform-choice island. It shares semantic tokens with the application
shell without importing desktop navigation or privileged archive behavior.

The product-local authentication contract lives in
[`packages/cloud-auth-hx`](../packages/cloud-auth-hx/README.md). It gives Haxe
code distinct anonymous and authenticated values plus exact GameCarry
permissions, without implementing passwords, cookies, tokens, or a provider
runtime.

The first runtime proof lives in
[`packages/cloud-auth-better-auth`](../packages/cloud-auth-better-auth/README.md).
It mounts Better Auth's official Fetch handler in Hono and converts only an
already-verified session into the portable Haxe contract. Better Auth retains
password, cookie, token, OAuth, revocation, origin, and CSRF authority; the
adapter does not duplicate those security systems.

The optional cloud application policy lives in
[`packages/cloud-service-hx`](../packages/cloud-service-hx/README.md). It scopes
catalogue reads to the authenticated account and owns expected-digest,
idempotent deletion before any concrete database or object-store adapter is
selected. [`packages/cloud-rpc-hx`](../packages/cloud-rpc-hx/README.md) adapts
that service to the official tRPC runtime and secure Hono host. Archive bytes
remain outside RPC and use a separate scoped transfer flow.

The operations proving ground is split between the pure
[`packages/gamecarry-ops-hx`](../packages/gamecarry-ops-hx/README.md) package
and the native [`apps/gamecarry-ops`](../apps/gamecarry-ops/README.md) command.
The pure package owns deterministic schemas, plans, and generated artifact
candidates; the app owns machine-local inspection and the `cafops` lifecycle.
The current devbox flow can set up a pseudonymous local binding, inspect, plan,
and verify, but it deliberately cannot apply changes yet.

Run the operator command in development with:

```sh
pnpm dev:ops -- --help
pnpm dev:ops -- dev setup
pnpm dev:ops -- dev plan
```

GameCarry topology, versions, paths, effects, and operator policy stay in this
repository. The
[backend contract](architecture/CAFOPS_BACKENDS_AND_EXTRACTION.md) explains the
host backends and why each backend result is verified independently.

## Planning documents

[The implementation PRD](../gamecarry-implementation-prd.md) is the design
baseline. Once initialized, **Beads is the live task authority**; Markdown
checkboxes and private agent plans do not replace Beads state.

Read the planning package in this order:

1. [Implementation PRD](../gamecarry-implementation-prd.md)
2. [Beads seed plan](../gamecarry-beads-seed-plan.md)
3. [Machine-readable Beads graph](../gamecarry-beads-seed.json)
4. [Codex bootstrap prompt](../gamecarry-codex-bootstrap-prompt.md)

Generated Beads IDs are recorded in
[the planning-handle map](beads-handle-map.md).

## Set up the tools

Use Node 22.22.0, pnpm 10.13.1, and Rust 1.96.0, then install the pinned
workspace. Rust, with its `rustfmt` component, builds the native tree helper.
That helper is disabled in the product, but the desktop packages and the
complete checks build it. The project-local Lix package downloads the exact Haxe
version and every descriptor under `haxe_libraries/`:

```sh
corepack enable
pnpm install --frozen-lockfile
bd prime
bd ready --json
```

Codex users can see messages such as `UserPromptSubmit hook (completed)` while
working here. [The Beads context-hook guide](BEADS_CODEX_HOOKS.md) explains what
runs, why `bd prime` context is injected, and why a successful refresh is not
itself a task-database write.

Print and validate the complete compiler/tool provenance with:

```sh
pnpm toolchain:check
```

The strict interoperability fixture must compile with no TypeScript diagnostics.
Regenerate it through the pinned Genes compiler and verify strict TypeScript
with:

```sh
pnpm test:strict-diagnostics
pnpm test:contracts
pnpm test:auth
pnpm test:auth:better-auth
pnpm test:cloud-service
pnpm test:rpc
pnpm test:native-tree-helper
```

Before proposing a change, run the same checks as hosted CI:

```sh
pnpm ci:verify:public
```

Maintainers run the complete contract:

```sh
pnpm ci:verify
```

The stable verification topology is authored in
[`caf/workflows/GameCarryVerification.hx`](../caf/workflows/GameCarryVerification.hx).
It names each lane, its dependency, its selection, and its bounded effect
ceiling. `pnpm ci:verify` is the entrypoint.

Some checks compile against a private development source. Without it, these
commands stop with an error:

- `pnpm test:cafetera-contract`, `pnpm test:cafops`, `pnpm test:cafops-cml`, and
  `pnpm dev:ops`, which use the source directly;
- `pnpm build`, `pnpm test`, `pnpm test:determinism`, and `pnpm ci:verify`,
  which include one of them.

`pnpm ci:verify:public` leaves out only those checks. It builds the public
packages once, so it does not compare two clean builds. The focused commands
above and `pnpm --filter <package> test` for every other package work without
the private source.

The current entrypoint validates the frozen lock and toolchain, regenerates all
Haxe output twice, compares deterministic file hashes, runs contract and CLI
tests, scans for secrets, checks formatting, and audits production dependencies.
The exact gates, authority split, and safe cleanup scope are documented in
[docs/CI.md](CI.md).

Genes is pinned to the last merged commit of
[PR #348](https://github.com/fullofcaffeine/genes-ts/pull/348), which is newer
than release 2.9.1. The pin includes
[PR #346](https://github.com/fullofcaffeine/genes-ts/pull/346). That change
corrects the Haxe `EReg` class, so strict TypeScript accepts a program that
calls `EReg.matchSub`. It also includes
[PR #136](https://github.com/fullofcaffeine/genes-ts/pull/136), which uses one
typed compiler plan for strict TypeScript array reads and indexed updates,
including nullable receivers, without changing classic JavaScript behavior. It
also retains the compiler-owned Haxe 4.3.7 JavaScript `Bytes` typing correction
from [PR #110](https://github.com/fullofcaffeine/genes-ts/pull/110) and
[PR #108](https://github.com/fullofcaffeine/genes-ts/pull/108), including normal
field-level dead-code elimination when that module is packaged inside Genes. The
override is selected automatically by `-lib genes-ts`; GameCarry does not patch
standard-library files or fork the Haxe compiler.

### Maintained dependency forks

GameCarry consumes reviewed compatibility fixes from forks under the
`fullofcaffeine` account. A fork is a copy of an external repository that we can
review and release on our own schedule; it does not mean the change has been
proposed to or accepted by the original project.

The dependency flow is:

1. fix and test the issue on a focused fork branch;
2. open a newcomer-friendly pull request against the maintained fork;
3. merge only after checking the exact dependency release GameCarry uses;
4. pin the merge commit through the package's native lock mechanism;
5. regenerate strict TypeScript and run the relevant runtime checks.

The current forks retain the published package versions while adding one focused
compatibility change to each exact release line:

| Package            | Maintained PR                                                                                                                                                             | Pinned merge                               | Purpose                                                       |
| ------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------ | ------------------------------------------------------------- |
| `hxnodejs 12.1.0`  | [#2](https://github.com/fullofcaffeine/hxnodejs/pull/2), [#3](https://github.com/fullofcaffeine/hxnodejs/pull/3), [#4](https://github.com/fullofcaffeine/hxnodejs/pull/4) | `fa1521f6268d37667beb54f7b1e2299c87af142a` | Preserve EOF and model exact Node method/callback forms.      |
| `image-size 1.2.1` | [compatible security backport #3](https://github.com/fullofcaffeine/image-size/pull/3)                                                                                    | `ec7466da94622bcc4b11235a21b8c6d7e32ce7ae` | Keep Metro's file-path API and stop parser loops.             |
| `tink_chunk 0.4.0` | [#2](https://github.com/fullofcaffeine/tink_chunk/pull/2), [#3](https://github.com/fullofcaffeine/tink_chunk/pull/3)                                                      | `cf756d57df1fd92734edfda7989324b3d6cf5bd1` | Provide typed zero-copy Node buffers and byte storage.        |
| `tink_core 2.1.1`  | [#1](https://github.com/fullofcaffeine/tink_core/pull/1), [#2](https://github.com/fullofcaffeine/tink_core/pull/2)                                                        | `b22c10614d0450b16b30bdc2727f268cfbd527af` | Give the dead Signal singleton one compatible API owner.      |
| `tink_io 0.9.0`    | [#2](https://github.com/fullofcaffeine/tink_io/pull/2), [#3](https://github.com/fullofcaffeine/tink_io/pull/3)                                                            | `6004cfe12d0f66d28487c1264732af5b52a1f981` | Use typed buffers and validate browser `ArrayBuffer` results. |
| `tink_cli 0.5.1`   | [fullofcaffeine/tink_cli#2](https://github.com/fullofcaffeine/tink_cli/pull/2)                                                                                            | `fde3159ce0a3e8f2d5f2cb24ca0a4fab61960dcc` | Use the typed Node standard-input stream.                     |

`config/toolchain.json` and `pnpm toolchain:check` verify the Haxe repositories,
versions, and merge commits. The Lix descriptors under `haxe_libraries/` are the
actual compiler inputs. The root pnpm override and frozen `pnpm-lock.yaml` pin
the exact `image-size` fork commit for Metro.

Do not re-run `bd init` in an existing clone. The `.beads/issues.jsonl` file is
an optional export, not the operational database or a sufficient backup.

## Architecture boundary

GameCarry remains separate from the Genes compiler repository. Product-specific
Electron, Expo, Minecraft, backup, cloud, and restore policy stays here.
Compiler changes require a reduced package-neutral downstream fixture and an
issue in the Genes repository.
