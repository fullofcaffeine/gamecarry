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
selected `.caf` state directory. It does not install tools, run a package
manager, or claim the workstation is ready. Repeating it preserves the exact
same binding. The state root, bindings directory, and binding file must be
ordinary local entries; symbolic links and multiply linked binding files fail
closed so setup cannot be redirected outside the selected state boundary.

`dev inspect`, `dev plan`, and `dev verify` are read-only after that binding
exists:

- inspection runs a closed set of version probes selected by the application;
- planning compares those facts with the reviewed repository locks and reports
  bounded differences; and
- verification performs a fresh inspection and exits non-zero while any
  difference remains.

The reports contain semantic IDs, digests, versions, and freshness facts. They
do not contain local paths, commands, credentials, or a deployment/readiness
receipt.

There is deliberately no `dev apply` command yet. GCOPS-6 must first supply the
closed Caf `Action`, exact plan-bound approval, effect ceiling, append-only
events, immutable artifacts, terminal receipt, and independent postcondition
validation. Until those authorities exist, `cafops dev apply` fails as an
unknown command instead of offering a shell or optimistic installer shortcut.

## Build and test

The app is compiled from Haxe to strict TypeScript by Genes, then checked by
TypeScript with `noUncheckedIndexedAccess` and related strict options enabled.

```bash
pnpm --filter @gamecarry/gamecarry-ops build
pnpm --filter @gamecarry/gamecarry-ops test
```

The command test uses a disposable state directory. It proves missing-binding
failure is effect-free, setup is idempotent, read-only commands do not mutate
state, reports do not leak native paths, and the unimplemented apply boundary
stays closed.

## Extraction boundary

The app owns native process APIs, machine-local bindings, CLI lifecycle, and
GameCarry policy. Those do not automatically move to Cafetera.

The candidate reusable seams live in the pure package: canonical devbox
toolset/inspection schemas, deterministic convergence planning, exact approval
binding, and generated-artifact lineage. General action and receipt validation
is deliberately deferred to GCOPS-6. After a second real product passes the same
conformance corpus and one additive evolution, a focused Cafetera pull request
may move only the product-neutral seam. GameCarry tool versions, IDs, topology,
paths, adapters, and operator policy remain here.
