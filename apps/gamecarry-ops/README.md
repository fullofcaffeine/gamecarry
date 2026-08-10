# GameCarry Ops

`@gamecarry/gamecarry-ops` is the privileged Node composition root for the
GameCarry Cafops dogfood. It turns the pure contracts and plans from
`packages/gamecarry-ops-hx` into bounded local observations and operator-facing
reports.

The package is intentionally product-named while GameCarry is its only real
consumer. The executable is named `cafops` so the workflow can exercise the
future Caf module shape without prematurely publishing a generic framework.

## Current command boundary

```text
cafops version
cafops dev setup
cafops dev inspect
cafops dev plan
cafops dev verify
```

`dev setup` creates one machine-local, pseudonymous target binding under the
selected `.caf` state directory. This is a small local filesystem effect, so a
failed setup does not claim that nothing changed. It does not install tools, run
a package manager, or claim the workstation is ready. Repeating a successful
setup preserves the exact same binding. In-project state is limited to
`.caf/**`; temporary test state is limited to recognized operating-system
temporary roots. Every existing path component must resolve to an ordinary
directory, and the binding file must be an ordinary singly linked file. This
prevents a symbolic-link ancestor from redirecting setup outside the admitted
state boundary. Cafops compares physical paths before it accepts the state root.
Therefore, two names for one directory, such as macOS `/tmp` and `/private/tmp`,
cannot hide an overlap with the GameCarry source tree. The state root also
cannot contain the source tree.

`dev inspect`, `dev plan`, and `dev verify` do not mutate local state after that
binding exists:

- inspection proves the running Node only when it is the exact digest-pinned
  runtime admitted by the stage-zero bootstrap;
- pnpm, Lix, Haxe, Git, and Beads remain absent/unverified in this slice instead
  of executing whatever program a `PATH` entry happens to select;
- planning compares those facts with the reviewed repository locks and reports
  bounded differences; and
- verification performs a fresh inspection and exits non-zero while any
  difference remains.

A program selected through `PATH` is executable code, not a read-only fact.
Later work may admit one exact managed executable or a bounded trusted-system
adapter, then record the artifact or receipt that proves where the observed
version came from. Merely printing the expected version is not enough.

The reports contain semantic IDs, digests, versions, and freshness facts. They
do not contain local paths, commands, credentials, or a deployment/readiness
receipt.

There is deliberately no `dev apply` command yet. GCOPS-6 must first supply the
closed Caf `Action`, authenticated and exact plan-bound approval, effect
ceiling, append-only events, immutable artifacts, terminal receipt, and
independent postcondition validation. Until those authorities exist,
`cafops dev apply` fails as an unknown command instead of offering a shell or
optimistic installer shortcut.

## Build and test

The app is compiled from Haxe to strict TypeScript by Genes, then checked by
TypeScript with `noUncheckedIndexedAccess` and related strict options enabled.

```bash
pnpm --filter @gamecarry/gamecarry-ops build
pnpm --filter @gamecarry/gamecarry-ops test
```

The command test uses a disposable state directory. It proves missing-binding
failure is effect-free, successful setup is idempotent, setup cannot escape
through a linked ancestor or path alias, source and state roots cannot contain
each other, read-only commands do not execute malicious `PATH`-selected tools or
mutate state, generated TypeScript contains no `any`, reports do not leak native
paths, and the unimplemented apply boundary stays closed. A setup failure is
reported as possibly partial rather than falsely claiming no effect.

## Extraction boundary

The app owns native process APIs, machine-local bindings, CLI lifecycle, and
GameCarry policy. Those do not automatically move to Cafetera.

The candidate reusable seams live in the pure package: canonical devbox
toolset/inspection schemas, deterministic convergence planning, structurally
exact approval binding, and generated-artifact lineage. The current approval
record binds a claimed actor and exact digests; it does not authenticate that
actor or grant mutation authority. General action, identity admission, and
receipt validation are deliberately deferred to GCOPS-6. After a second real
product passes the same conformance corpus and one additive evolution, a focused
Cafetera pull request may move only the product-neutral seam. GameCarry tool
versions, IDs, topology, paths, adapters, and operator policy remain here.

The repository-wide
[backend and extraction contract](../../docs/architecture/CAFOPS_BACKENDS_AND_EXTRACTION.md)
defines Ansible as the first host backend, keeps Pulumi optional for real
provider resources, and records which pure seams may later move to Cafetera.
