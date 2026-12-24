# ADR 0008: Dogfood Cafops through product-local, extraction-ready operations

- **Status:** Accepted
- **Date:** 2026-08-02
- **Decision owner:** GameCarry operations composition and Cafetera integration
- **Tracked by:** `gc-d5s.4.2` and its ordered `GCOPS-*` children

## Context

GameCarry needs one understandable way to build its applications, prepare a
developer machine, and eventually deploy `gamecarry.f12.co` to one server. The
long-term goal is a reusable Caf operations module, but designing that module in
the abstract would hide which concerns are truly shared and which belong to one
product or provider.

The useful first question is smaller:

> Can GameCarry describe, preview, approve, execute, and independently verify
> one real deployment while leaving behind mechanics that a second product can
> reuse without importing GameCarry policy?

An independent architecture review compared the live GameCarry, Cafetera, and
legacy infrastructure evidence at these exact commits:

- GameCarry `3c4e69d45c5c5c9833f364421fa37c65bf714c`;
- Cafetera `6e27e1e8eac00298d3da65a4bc88d4014a002163`; and
- fullofcaffeine `d4f3bd8933eccb3ca8d7073ae679281a4e8bf42d`.

The review is design input. This ADR, typed code, fixtures, receipts, and Beads
remain the project authorities.

## Decision

Keep every executable under `apps/*` as an independent composition root. Share
Haxe code through focused packages when it owns stable contracts, pure plans,
validation, policy vocabulary, or view models—not merely because all apps use
Haxe.

The first operations implementation will have two owners:

- `packages/gamecarry-ops-hx` owns pure schemas, canonical codecs, desired and
  change planning, deterministic generators, policy inputs, and evidence
  validation; and
- `apps/gamecarry-ops` owns the privileged Node composition, local bindings,
  secret resolution, process/SSH/Ansible integration, evidence persistence, and
  the `cafops` executable.

Generated artifact mechanics will start product-local but are shaped for later
promotion: the archive generator will take explicit verified byte entries rather
than walking GameCarry paths, nginx/Ansible projections will contain no native
binding values, and exact bytes will use Cafetera artifact and lineage
contracts. Each output will get its own lineage record so its URI, digest, media
type, and role cannot be separated by independent array normalization.
GameCarry's hostname, routes, filenames, retention policy, and eventual apply
approval stay in its thin composition layer.

The package remains honestly product-local as
`@gamecarry/gamecarry-ops`/`gamecarry.ops.*`. Its internal seams should be easy
to extract: product-neutral primitives accept closed typed inputs, GameCarry
composition supplies product IDs and policy, and conformance tests exercise the
public behavior. We will not publish or freeze a generic Caf module before a
second real consumer proves the same seam.

Dogfooding must not create a parallel copy of contracts Cafetera already owns.
`gamecarry.system@1` owns product topology. `gamecarry.ops.profile@1` is a thin
composition record over selected Cafetera infra, operations-intent, tool-plan,
effect-policy, graph, and headless contracts. Generic host, operation, devbox,
canonicalization, or validation vocabulary stays Cafetera-owned when an adequate
public contract already exists.

The shared desired-state planner will name its reviewed input `subjectRef`, not
`deployableRef`. Deployment will supply a deployable ID, while devbox
convergence will supply the selected Caf `DevboxProfile`. Detailed tool
requirements and observations will stay in product-local canonical evidence
artifacts, then lower into the same target observation, effect ceiling, change
plan, and exact approval contract. This makes a later extraction mechanical
without pretending that a workstation is a server deployable.

## Application and deployment shape

- `/` and `/download` belong to one `apps/web-landing` static release and one
  deployable identity.
- `apps/web-react-proof` remains a separately runnable renderer proof.
- `apps/cli` remains a local/downloadable command.
- `apps/gamecarry-ops` is an operator tool, not a resident product service.
- The first production server role is only
  `caf:gamecarry:deployable:web-landing`, served by nginx on one Linux host.
- A loopback API/systemd service is added only after a real cloud API exists.

## Cafetera seams proved at the selected revision

`pnpm test:cafetera-contract` compiles from a clean archive of the selected Git
object. The local checkout is only a binding; its path and uncommitted work do
not enter source identity.

The fixture emits a canonical inventory of the selected record fields and public
schema/codec signatures, rather than merely importing type names. A field or
signature change therefore changes the locked compatibility digest.
`tools/cafetera-contract/surface-inventory.json` records the exact source, test,
and documentation evidence behind each classification.

The selected revision contains:

- protocol `Action`, `Artifact`, and `Receipt` envelopes;
- workspace locks, locked module sources, and local source-binding codecs;
- infra profile and provider-binding schemas;
- action-host target/attempt descriptors;
- the pure target-scoped effect-policy evaluator;
- implemented no-effect deploy, health, rollback, build, tool, and devbox
  schemas;
- generated-artifact lineage; and
- repository-relative materialization plans.

The inventory also records important limits rather than treating every document
as implemented code:

- provider binding, action-host descriptors, operations intent, tool/devbox, and
  generated-artifact lineage are implemented at the bounded schema level, but
  their selected-revision architecture documents still contain stale future,
  first-implementation, or spec-only posture language;
- native operations execution, provider mutation, tool installation, and
  workstation convergence are absent;
- release, OTA, and store intents are documentation-only; and
- the materialization surface is a narrow repository-relative plan/action
  contract, not a general native filesystem executor.

This remains compile-time API compatibility evidence. Cafetera's own tests own
the behavior behind those signatures, and neither the fixture nor a successful
codec call would prove a deployment, health result, or native effect.

## Product-local seams retained deliberately

GameCarry owns these until repeated use proves a neutral replacement:

- application/build/deployable relationships, `gamecarry.f12.co`, `/`, and
  `/download`;
- desired state, native target observation, change plan, plan-bound approval,
  and truthful operation outcome claims;
- an operations attempt planner from a GameCarry change plan to Caf `Action`;
- GameCarry effect IDs, approval and rollout policy, health meaning, retention,
  and production bindings; and
- native secret, Ansible, DNS, TLS, HTTP, filesystem, and evidence-store
  adapters.

The first desired/observation/change/approval implementation will reuse
Cafetera's canonical protocol primitives directly. Its reusable candidate seam
is the pure relationship among exact artifacts: desired state binds reviewed
inputs and an effect ceiling; native observation binds fresh target evidence; a
change plan either carries no effects or the declared effects; and an approval
candidate is structurally valid only for the exact current plan, target
fingerprint, observation, artifact set, effects, and time window. This pure
record does not authenticate its claimed actor or grant permission. A later
trusted action host must admit identity and policy separately. Product schema
IDs and product effect choices remain GameCarry-owned until extraction.

The existing Cafetera `ActionHostAdapterAttemptPlanner` consumes an application
public-action request. Deployment will not be disguised as that application
request merely to reuse the class. The protocol envelope and action-host
descriptors are reused; the operations lowering remains product-local.

## First effect backend

Generate deterministic release, nginx, and Ansible artifacts. Ansible is the
first replaceable host-mutation backend because its plan and check/diff output
are inspectable and operators can run the same inputs manually.

Ansible output and exit status are evidence, not success. Cafops independently
observes deployed files, nginx configuration, HTTP routes, DNS, and TLS before
it may produce a verified outcome. Native deployment code is initially limited
to read-only probes, the secret boundary, orchestration, evidence, and receipt
validation. The separate developer bootstrap is an explicit local effect and
does not imply deployment authority.

The maintained
[backend and extraction contract](../architecture/CAFOPS_BACKENDS_AND_EXTRACTION.md)
defines the complete authority flow. Ansible is the first host backend. Pulumi
is added only for an actual provider-managed resource requirement; it is not a
mandatory layer. Neither backend may mint approval, expand the effect ceiling,
or turn its own exit status into a verified Cafops outcome.

## Devbox bootstrap boundary

The planned tiny stage-zero shell launcher will exist only to acquire the
runtime that can start Cafops. Its default `plan` command will be read-only.
`apply` will verify a pinned Node release key, PGP-signed checksum document,
selected archive size and digest, extracted runtime version, and local bootstrap
bundle before changing one user-local `current` link. Versions will remain side
by side, and a repeat apply will not rewrite managed state.

The stage-zero lock will be strict tab-separated data because it must be parsed
before Node, Python, or `jq` can be assumed. The launcher will validate the
complete closed shape and never execute it. Its bounded bootstrap receipt will
record only artifact identities, signer, platform, and result; full mutation
authority and general Caf `Action`/`Receipt` integration remain GCOPS-6 work.

The product-local `cafops dev setup` command creates only a pseudonymous binding
inside the admitted `.caf/**` state boundary. Its inspect/plan/verify commands
must not execute ambient PATH-selected tools and call that read-only evidence.
They may admit an exact managed executable or a separately trusted bounded
adapter; otherwise the tool remains absent/unverified and planning reports the
missing evidence honestly.

## Cafetera contribution and extraction gates

Contributing a missing neutral Cafetera contract and extracting existing
GameCarry implementation are different operations.

As soon as one real GameCarry composition proves a genuinely neutral missing
contract with fail-closed fixtures, that contract may be added through a focused
pull request in Cafetera's private repository. This is a dependency
contribution, not promotion of the GameCarry operations framework. After the PR
merges, GameCarry updates its exact Cafetera commit/tree lock, reruns the
compatibility and downstream CML evidence, and removes any superseded local
bridge.

Moving existing GameCarry implementation—whether one seam or a larger operations
module—into Cafetera requires all of the following:

- a second real non-GameCarry consumer;
- one meaningful product or host variation;
- one additive schema evolution used by both consumers;
- identical canonical codecs, planners, validators, outcomes, and conformance
  tests without product conditionals;
- a product-neutrality scan; and
- a mechanical move/import/schema migration that leaves a smaller GameCarry
  wrapper and acceptance of the authority boundary by the Cafetera owner.

GameCarry topology, domains, routes, bindings, credentials, approvers, rollout
windows, health policy, release policy, and production operations remain
GameCarry-owned after extraction.

## Safety stops

Stop rather than broaden the design if the proof needs an arbitrary public shell
action, leaks a secret into authored or durable output, treats generated
files/tool status/graph state as health proof, accepts stale or mismatched
approval, exceeds an effect ceiling, cannot validate a receipt, lacks an
independent postcondition observation, cannot verify rollback, or changes an
unchanged verified target on the second apply.

## Consequences

This approach adds a small product-local layer before a reusable Caf module
exists. That is intentional: GameCarry can proceed with real evidence, while the
likely reusable seam stays visible and testable. The cost is temporary
namespacing and a later mechanical migration; the benefit is avoiding a generic
operations framework whose authority and adapters have never survived a real
deployment.

## Amendment 2026-12-24: remove contracts that Cafetera removed upstream

Tracked by `gc-d5s.4.5.1`.

### Why

GameCarry builds against one pinned Cafetera revision
(`8247c4944ddf7bdaef7fbe1a61d6e4a875996e7e`). Current Cafetera no longer has
several modules that this ADR selected. GameCarry could not move its pin while
it still used them. This amendment removes those uses at the old pin. The pin
did not change.

The modules were removed upstream. They were not rejected as a design. The Caf
fleet is deciding in `cafetera-y2br` whether to recover or replace them. If they
return in some form, GameCarry can declare this intent again from the facts
below.

### What was removed

| Upstream module that no longer exists              | GameCarry part removed                                                                                                                     |
| -------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------ |
| `caf.system.infra_profile`                         | `caf/infra/GameCarryProduction.hx`, the production infrastructure profile                                                                  |
| `caf.system.ops_intent`                            | the build profile and the deploy, health-check, and rollback intents in `caf/infra/GameCarryOperations.hx`                                 |
| `caf.system.cafops.CafopsPreview*`                 | `caf/infra/GameCarryPreviewPipeline.hx`, its plan input port, the receipt publisher, the test-only native runner, and the preview fixtures |
| `caf.system.craft_convention_profile`              | `caf/craft/spec/GameCarryDesktopCraftFrameworkSpec.hx`                                                                                     |
| `caf.system.action_host`, `infra_provider_binding` | their entries in the `tools/cafetera-contract` compatibility fixture; no product code used them                                            |

A check of every `caf.*` type that GameCarry names found 57 imported or
fully-qualified symbols and 41 fixture type names that current Cafetera does not
have. After this change it finds none.

### What changed in code that stays

- `gamecarry.ops.profile` is now version 2. Version 1 selected infra-profile,
  provider-binding, build, deploy, health-check, and rollback declarations.
  Version 2 selects the system, the environment, the devbox profile, and the
  effect policy. The statement in this ADR that the profile composes Cafetera
  infra and operations-intent contracts applies to version 1 only.
- The workspace validator no longer checks that each operation targets a
  GameCarry deployable, because no operation declaration exists.
- Cafetera's environment schema still requires one infrastructure reference.
  `caf/infra/GameCarryEnvironments.hx` keeps the ID
  `caf:gamecarry:infra-profile:production` as a stable name. No declaration has
  that ID.
- `apps/gamecarry-ops/src/caf/host/process/ProcessHostComposition.hx` was
  deleted. Its only caller was the removed native preview runner. Cafetera's
  private process composer admits only the type name
  `caf.host.process.ProcessHostComposition`, so the file could not move to a
  GameCarry package.
- The compatibility fixture still proves the bounded process runtime port. That
  module exists in current Cafetera, but no GameCarry code calls it now.

`gamecarry.system@1`, the five named environments, the devbox profile, the
Cafops toolset intent, the verification lanes and policy, the release archive,
nginx and Ansible generators, and the action, approval, and evidence code did
not change.

### Product facts that the removed declarations held

These facts are still GameCarry decisions. Each one was checked against the
deleted source before it was written here.

- **Host shape.** One Linux host serves the site. nginx is the public boundary.
  The site is one immutable static release that is published atomically.
- **Public entry.** The site is reached through public HTTPS and needs a DNS
  record and a TLS certificate for the public origin. The hostname
  `gamecarry.f12.co` and the `/` and `/download` routes remain declared in
  `caf/apps/GameCarryApps.hx`.
- **Secrets.** The DNS provider credential is named only by a symbolic
  reference. Authored CML and durable evidence never contain its value.
- **Deploy order.** Preview comes before apply. The deploy mode was named
  `preview-first-atomic-release`. An operator must approve the exact plan before
  an apply. A terminal receipt is required.
- **Preview order.** The removed pipeline ran nginx syntax validation, then
  Ansible syntax validation, then Ansible `--check --diff`. It stopped at the
  first failure.
- **Health signals.** Health needs five independent signals: release digests,
  nginx configuration, the root route, the download route, and external HTTPS.
  The observations must be fresh. A stale observation must not be promoted.
- **Rollback.** Rollback needs a captured baseline of the release,
  configuration, and service. It needs its own approval of the exact rollback
  plan. It returns to the previous verified release. An independent health check
  must verify the result. A failed health check after an apply is the trigger.
- **Not in scope.** No application daemon in the static-only slice. No
  multi-host topology.
- **Desktop Craft guidance.** The removed Craft profile recommended the Haxe,
  React, and Electron stack. It named Electron main as the native owner and
  direct native debugging as the debug path. It said that the profile must stay
  removable and must not generate UI, own native paths, run work, or publish
  evidence. `docs/architecture/craft-desktop-tracer.md` keeps the ownership
  model.

None of these facts claims that a host exists, that a deployment ran, or that a
route is healthy.
