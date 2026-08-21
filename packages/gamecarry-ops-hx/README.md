# GameCarry Ops Haxe core

This package is the pure, no-effect proving ground for the operations layer that
may later become a reusable Cafetera module. It is deliberately named and scoped
to GameCarry while only one product has exercised the design.

## Why it exists

GameCarry needs typed answers to questions such as “what belongs in the public
site?”, “which operation declarations are selected?”, and “what evidence would a
later deployment need?” Those answers should compile deterministically before
any process, provider, workstation, or server can be changed.

The package does **not** implement a parallel infrastructure framework. Its
authored CML surface owns only two product-specific schemas:

- `gamecarry.system@1` describes GameCarry applications, its public origin, and
  the `/` and `/download` route ownership; and
- `gamecarry.ops.profile@1` selects declarations implemented by Cafetera's
  infra-profile, operations-intent, tool-plan, graph, and headless modules.

It also consumes Cafetera's product-neutral `caf.cafops.toolset-intent@1`
schema. GameCarry supplies its concrete tool, selection, artifact, target,
effect, and evidence references through inline CML-HX. Cafetera owns the closed
vocabulary and projections. Native installed state and the exact lock-derived
planning artifact remain separate owners.

Its runtime planning surface adds four product-local schemas that exercise a
candidate reusable seam without pretending it is already a Cafetera framework:

- `gamecarry.ops.desired-plan@1` binds reviewed workspace, implementation,
  target, subject, artifact-set, and effect-ceiling facts;
- `gamecarry.ops.target-observation@1` records fresh, provenance-backed native
  evidence outside authored CML;
- `gamecarry.ops.change-plan@1` records either an effect-free `no-change` result
  or an approval-required `apply` proposal; and
- `gamecarry.ops.approval@1` binds a claimed operator disposition to the exact
  plan, desired state, target fingerprint, observation, artifact set, effects,
  and validity window.

That approval is a pure structural candidate, not proof of identity or
permission. GCOPS-6 now admits it through a separate security path:

```text
verified login session
  -> product permission
  -> exact plan-bound approval
  -> bounded Caf Action
  -> target-scoped Caf effect policy
```

For example, an operator can approve one exact static-release plan for one exact
server. Cafops rejects the request if the session expired, the actor changed,
the plan changed, or the effect list changed. The same rejection occurs when a
native adapter is available but policy did not permit its effect.

An admitted `BoundedAttemptPlan` is permission to start one bounded attempt. It
is not proof that an adapter ran or that the server changed. The plan has no
command, path, environment, provider ID, credential, or open metadata object.

The evidence validator then requires the same action, actor identity, effects,
plan digest, approval digest, artifacts, and terminal output. It uses Cafetera's
generic event, artifact, effect-receipt, receipt, replay, and canonical bundle
contracts. A deterministic guard rejects obvious credentials and machine-local
paths before any event or artifact can enter durable storage.

The desired-state schema calls the reviewed thing a `subjectRef`. A static-site
deployment supplies its deployable ID; devbox convergence supplies the exact Caf
`DevboxProfile` ID. This keeps the shared planner honest without inventing a
second planner for workstations.

All four reuse Cafetera's `Digest`, `ScopeRef`, `EffectRef`, `Rfc3339Timestamp`,
`ProvenanceRef`, canonical JSON, and ordering contracts. GameCarry does not
maintain substitute primitives.

GCOPS-4 adds a deliberately smaller generation seam:

- a deterministic store-only ZIP builder that accepts only caller-supplied,
  digest-verified regular files under strict portable relative paths;
- bounded nginx and Ansible projections with no host path, command, inventory,
  provider, or secret input;
- Cafetera `ArtifactBytes` for exact content identity; and
- one `caf.generated.artifact-lineage@1` record per output. Keeping each lineage
  record one-to-one preserves the association between its artifact URI, digest,
  media type, and role instead of relying on the ordering of parallel arrays.

GCOPS-5 adds two product-local evidence schemas around Cafetera's no-effect
devbox profile:

- `gamecarry.ops.devbox-toolset@1` is the canonical desired set derived from
  reviewed repository and bootstrap locks; and
- `gamecarry.ops.devbox-inspection@1` is a fresh, redacted observation of which
  required tool facts were actually admitted on one workstation.

`DevboxConvergencePlanner` compares those artifacts and emits only bounded
change meanings: acquire a portable tool, reconcile a workspace-managed tool, or
ask the operator to satisfy a system prerequisite. It contains no command, path,
package-manager invocation, or secret. A matching inspection binds the desired
toolset digest into the existing target observation. It also produces a stable
state digest that excludes evidence timestamps. A `sourceDigest` means the
observation cites admitted source evidence; a matching version string without
that evidence is not convergence.

Version 1 uses one `sourceDigest` field for several identity meanings. It is
therefore evidence only. Any version-1 difference produces `Blocked`, not an
apply plan or approval request. A later version-2 schema must name exact
selection, artifact, installed-tree, entrypoint, and provenance identities
before `Apply` becomes available.

The generated Ansible artifact is forcibly `check_mode`/`diff` preview-only in
this slice. It cannot become the apply backend by changing a command-line flag.
The preview hashes the release archive but does not expand it. Ansible cannot
safely simulate expansion when check mode only predicts the destination
directory. The generated directory, nginx template, and release-link tasks still
produce their normal read-only diffs. Cafops validates the archive bytes and
paths separately before this preview. GCOPS-7 must introduce and verify the
separately approved mutation plan, staging, native nginx validation,
publication, and postcondition evidence.

## What the proof covers

`caf/Workspace.hx` composes 44 authored declarations:

- the GameCarry system and the thin operations selection;
- one Caf infrastructure profile;
- Caf build, deploy, health-check, and rollback intents;
- one Caf devbox profile;
- one Cafops toolset declaration with GameCarry values;
- one Cafops preview pipeline;
- 31 ordered Test Strategy leaf lanes;
- one aggregate `ci:verify` gate; and
- one AgentSpec policy that refers to the aggregate gate by identity.

The check compiles that workspace twice from a clean archive of the exact
Cafetera Git revision. It verifies identical canonical bytes, validates
cross-declaration selections, projects Cafetera-owned graph and headless views,
and runs fail-closed fixtures for dangerous or misplaced authored data.

The Test Strategy fixture resolves the aggregate gate into the exact
dependency-first lane order. It compares that plan with a canonical golden and
with the current root package-script chain. It also proves that an unsupported
native command fails closed. The plan is descriptive: every current adapter is
marked unsupported, and the output cannot claim execution, process output, an
exit code, or a receipt.

The test-run consumer fixture then selects the real GameCarry checksum lane. It
builds Caf's version-3 Action from the exact plan and native-binding digests. It
validates clean exit, start failure, cancellation, and uncertain-child
observations. It produces canonical candidate bytes twice and checks defensive
ownership of mutable input and byte buffers. Negative controls reject another
binding, reused invocation/run identity, and a semantic pass invented by the
compatibility adapter. The fixture performs no native execution and publishes no
receipt.

The same check creates the four planning artifacts twice, compares them with a
checked-in canonical golden, verifies the exact effect-free no-change behavior,
round-trips untrusted wire data, and runs a systematic property-mutation matrix.
Those mutations prove that stale evidence, forged artifacts, target drift,
changed workspace or implementation input, changed artifact or effects, and
expired or mismatched approval all fail closed.

The action fixture authenticates a typed operator, applies the product
permission rule, admits one exact approval, and lowers it to a Caf `Action`. It
also creates and replays one canonical terminal evidence bundle. Negative
fixtures cover expired sessions, changed actors, unknown effects, stale approval
input, mismatched events and receipts, missing lineage, and unsafe durable text.
The fixture proves that adapter availability never grants permission.

It also creates desired devbox tools and matching/mismatching evidence fixtures
twice, round-trips both untrusted wire shapes, proves fully admitted matching
evidence becomes an effect-free no-change plan, and proves missing or changed
evidence requests only the one declared devbox mutation effect. The real native
composition currently admits only a digest-verified managed Node runtime. It
does not execute PATH-selected pnpm, Lix, Haxe, Git, or Beads merely to read a
version, so those requirements remain absent until a managed receipt or bounded
trusted-system adapter exists. Negative fixtures reject platform drift, missing
or extra facts, forged artifacts, duplicate requirements, invalid
management/rule combinations, secret-like values, machine-local paths, and
secret or local-path data hidden in provenance.

It also generates the release archive, nginx template, Ansible preview, and
their Cafetera lineage twice. Adversarial fixtures reject traversal, absolute
and platform-aliased paths, reserved names, links, special files, case
collisions, digest mismatch, unsafe routes, duplicate routes, and mismatched
artifact metadata. These results prove deterministic candidate bytes only—not
that nginx or Ansible is installed, a preview ran, a file was materialized, a
server changed, or a route is healthy.

When `ansible-playbook` is present, the check runs the exact generated playbook
through native syntax validation and an in-process localhost `--check --diff`
preview, then proves that its publication targets remain absent. When `nginx` is
present, it renders only the symbolic release-root binding into a disposable
directory and runs native `nginx -t`. A missing native tool is skipped, never
reported as a successful receipt; GCOPS-5 owns pinned prerequisite convergence.

The separate [`bootstrap` guide](../../bootstrap/README.md) documents the
minimal stage-zero launcher. That launcher admits a signed, digest-pinned Node
runtime and an exact bootstrap bundle into a user-local side-by-side release. It
does not claim the full developer environment is ready; typed inspection and
later Caf action receipts own that stronger conclusion.

```bash
pnpm test:cafops-cml
```

The output reports content digests and projection sizes. They are evidence of
deterministic no-effect planning, not evidence that software is installed, a
server was changed, a route is live, an operator is authenticated, or a receipt
exists.

## Mounting the normal Caf command

Caf now owns `caf ops preview plan`. GameCarry consumes that command through
`GameCarryPreviewPlanInputPort`. The port mounts the CML pipeline and accepts
one reviewed, native-free binding from the application composition root.

The pipeline uses `caf.cafops.preview-pipeline@2`. It cites the existing
production infrastructure profile and the web-landing deploy intent. Each
current operation belongs to the `configure` phase. Each operation also cites
the existing Ansible tool plan and adapter-attempt plan.

The infrastructure profile supplies the desired production shape. The pipeline
target remains `caf:gamecarry:target:local-preview`. Thus, this declaration does
not select or authorize a production host.

The local preview has no `provision` operation. Therefore, it has no provider
binding and no Pulumi plan. GameCarry will add those references only after it
defines a real local provisioning path. This rule prevents CML from claiming a
provider integration that does not exist.

The port does not read a host, scan a directory, load a binding file, select a
latest artifact, or run Ansible. A future GameCarry `caf` executable must first
produce or select the exact generated artifacts and target observation through
their proper owners. It can then construct this port and call Caf's command.

This split prevents a convenient CLI wrapper from inventing a target fingerprint
or presenting fixture artifacts as production evidence. The current focused test
proves the real Caf command with a disposable test binding and proves that an
unmounted pipeline ID fails closed. A user-facing executable remains deferred
until its reviewed binding has a truthful build and observation path.

## Extraction boundary

Keep GameCarry application IDs, hostname, routes, selected tool versions,
production policy, and environment bindings in this repository. When a fixture
proves a genuinely neutral missing seam, move that seam through a focused
Cafetera pull request, merge it, update the exact source lock here, and delete
the local candidate. Do not accumulate duplicate generic host, operation,
devbox, graph, or canonicalization models in this package.

The planning algorithms are intentionally parameterized by Cafetera value
objects and exact canonical artifacts. They contain no hostname, route,
provider, local-path, command, or GameCarry string recognition. The temporary
`gamecarry.ops.*` schema IDs and derived-ID prefixes are the product wrapper;
after a second consumer proves the same semantics, promotion should be a
namespace/API move plus conformance-fixture reuse, not a planner redesign.

The complete operations framework is not considered reusable until a second real
product and an additive schema evolution pass the same conformance suite.

See the
[backend and extraction contract](../../docs/architecture/CAFOPS_BACKENDS_AND_EXTRACTION.md)
for the exact Ansible/Pulumi/native-adapter authority split and the mechanical
Cafetera promotion process.
