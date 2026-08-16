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
  bounded differences;
- version-1 differences report `blocked` and never create an approval-bearing
  change plan; and
- verification performs a fresh inspection and exits non-zero while any
  difference remains.

A program selected through `PATH` is executable code, not a read-only fact.
Later work may admit one exact managed executable or a bounded trusted-system
adapter, then record the artifact or receipt that proves where the observed
version came from. Merely printing the expected version is not enough.

The reports contain semantic IDs, digests, versions, and freshness facts. They
do not contain local paths, commands, credentials, or a deployment/readiness
receipt.

Each report also contains `stableStateDigest`. This digest excludes observation
times, so two fresh observations of the same facts have the same precondition
identity. The full inspection digest still includes time and evidence lineage.

There is deliberately no `dev apply` command yet. GCOPS-6 supplies the security
and evidence foundation for that future command, but it does not supply a host
adapter.

The future command will use the exact `caf.effect.toolset.publish` effect owned
by Caf. The earlier broad `caf.effect.gamecarry.devbox.mutate` effect is not
part of the new apply path.

Caf also owns the immutable `caf.cafops.plan-bundle@1` record. GameCarry fills
that record with its compiled CML, observations, locks, and generated artifact
digests. The record is a reviewable plan. It is not permission to change the
workstation, and it is not proof that a change occurred.

The pure core now admits an authenticated operator, a product permission, and
one exact approval. It then creates a bounded Caf `Action` and applies
target-scoped effect policy. Availability of Ansible, Pulumi, or another adapter
never grants permission.

The native `ActionRunStore` records one action lifecycle in a disposable or
configured state root. It publishes an exclusive claim before an adapter can
start. It then stores append-only events, content-addressed artifacts, and one
canonical terminal evidence bundle.

An exact retry with a terminal bundle returns the stored result. A claim with no
valid terminal bundle reports `recovery-required`. Cafops must inspect the
native target before it can decide whether to resume or recover. It never starts
a blind second attempt.

This store is not connected to a public apply command. GCOPS-7 must add the
bounded Ansible adapter and independent server observations. Until then,
`cafops dev apply` fails as an unknown command instead of offering a shell or
optimistic installer shortcut.

## Native preview tracer

The test suite contains one native tracer for the generated nginx and Ansible
inputs. It is not a public Cafops command and it cannot publish a release.

The tracer compiles three closed preview operations from CML. Caf then turns
each operation into one exact `Action` with a fixed target and effect set.
GameCarry supplies one fixed native adapter for each action. No action accepts
an arbitrary command, executable, argument list, or environment from CML.

The operations run in this order:

1. nginx validates the candidate site configuration.
2. Ansible validates the generated playbook syntax.
3. Ansible runs the playbook with `--check --diff` on disposable local state.

The third operation verifies the release archive by SHA-256. It does not expand
the archive because Ansible cannot safely simulate that step in check mode.
Actual expansion belongs to the later approved apply action.

Ansible is useful here because it provides mature Linux modules, check mode,
diffs, and an operator-readable manual fallback. Caf does not trust Ansible as
the control plane. Caf owns planning, action identity, effect policy,
sequencing, evidence requirements, and receipt validation.

The runner starts the next action only after the previous action has a valid
terminal receipt. It writes only canonical evidence under an owner-private
directory whose full controlling path passes Caf's native trust check. Raw
arguments, output, native paths, and credentials do not enter durable evidence.
The record retains the safe adapter and executable digests needed to verify the
exact native binding.

The full native runner uses standard Haxe-to-Node output. Caf's current native
process adapter is verified on that supported path. Product planning and CML
fixtures continue to use strict Genes TypeScript. A future Genes compatibility
slice can remove this split only after Caf's native runtime passes the same
security and lifecycle tests through Genes.

The disposable Linux proof runs inside Docker. Docker supplies an isolated test
host; it is not an infrastructure backend. Two fresh runs completed all three
actions, validated all three receipts, and left both publication targets absent.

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

The same test compiles the action store from Haxe to strict TypeScript. It
proves exclusive claims, exact retries, interruption handling, event order,
immutable artifact bytes, terminal reuse, and symbolic-link rejection. It also
rejects secret-like durable evidence, extra event files, and a corrupt terminal
record before those records can authorize another attempt.

The test also compiles the complete native preview tracer from Haxe to Node
JavaScript and checks the generated program's syntax. The default gate does not
require nginx, Ansible, or Docker. The separate disposable-host proof owns those
native prerequisites and runtime observations.

## Extraction boundary

The app owns native process APIs, machine-local bindings, CLI lifecycle, and
GameCarry policy. Those do not automatically move to Cafetera.

The candidate reusable seams live in the pure package. They include the devbox
schemas, deterministic planning, exact approval admission, action lowering,
effect-policy composition, and evidence validation. The native immutable-store
pattern is also a candidate after recovery work proves its full lifecycle.

After a second real product passes the same conformance corpus and one additive
evolution, a focused Cafetera pull request can move only the product-neutral
seam. GameCarry tool versions, IDs, topology, paths, adapters, and operator
policy remain here.

The repository-wide
[backend and extraction contract](../../docs/architecture/CAFOPS_BACKENDS_AND_EXTRACTION.md)
defines Ansible as the first host backend, keeps Pulumi optional for real
provider resources, and records which pure seams may later move to Cafetera.
