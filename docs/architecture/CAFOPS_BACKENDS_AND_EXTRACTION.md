# Cafops backends and Cafetera extraction

This document explains how Cafops may use Ansible, Pulumi, and small native
adapters without making any of them the source of truth. It also records which
parts are candidates for a later Cafetera module.

The current implementation does **not** deploy a server. It proves typed intent,
deterministic plans, secure action admission, immutable action evidence, a
bounded local bootstrap, and read-only developer-environment reporting. Beads
records the live status of the later apply work.

## The short version

- **Ansible is the first host-mutation backend.** It will configure one Linux
  server, stage an immutable release, install nginx configuration, and switch
  the active release.
- **Pulumi is optional.** Add it only when Cafops must provision a host or
  manage provider resources such as DNS, certificates, or object storage.
- **Caf owns the reusable planning contract.** It builds one immutable bundle
  and one candidate Action from compiled CML and fresh observations.
- **GameCarry remains the product authority.** It selects the tools, target,
  components, operator policy, approval window, adapters, and product outcome.
- **Identity is verified before admission.** A reviewed authentication provider
  establishes the operator identity. The action host then admits that identity
  and an approval for one exact attempt.
- **Independent probes verify the result.** An Ansible or Pulumi exit code is
  evidence from an attempted effect; it is not proof that the deployment is
  healthy.

## One authority flow

```text
reviewed Haxe/CML intent
  -> canonical desired state
  -> fresh admitted observation
  -> deterministic change plan
  -> generated and digest-locked backend inputs
  -> preview evidence
  -> credential verification and authenticated operator identity
  -> approval of the exact plan, target, and effects
  -> bounded Caf Action
  -> Ansible, Pulumi, or native adapter attempt
  -> append-only events and immutable evidence
  -> independent postcondition observations
  -> validated terminal receipt and truthful outcome
```

The graph or status screen is a rebuildable explanation of this evidence. It
cannot approve, execute, or prove an operation.

## CML-first verification workflows

Stable workflow meaning starts in CML when Cafetera has a closed schema for it.
GameCarry now describes its full local verification gate with Cafetera's Test
Strategy CML. The declarations own:

- 20 stable leaf-lane identities;
- their dependency order;
- semantic selections such as `pnpm:@gamecarry/contracts-hx:test`;
- bounded effect ceilings;
- the complete `action-backed-run-v1` evidence requirements; and
- one aggregate `caf:test-lane:gamecarry:ci-verify` gate.

This is CML-first, not CML-only. The current `pnpm ci:verify` script still owns
the native bootstrap path. A bounded compatibility check proves that the script
selects the same lanes in the same order. The CML resolver produces a
deterministic dependency-first plan. Every current adapter is marked
unsupported. Therefore, the plan cannot start a process or claim a result.

The first consumer tracer uses Caf's generic version-3 test Action and lifecycle
contract with the real GameCarry checksum lane. It proves identity binding,
canonical observation bytes, defensive ownership, clean exit, start failure,
cancellation, and uncertain-child states. It also rejects another binding and a
fabricated semantic pass.

This tracer does not execute a process. It does not publish an artifact or a
receipt. Those actions need Caf's later artifact-commit and receipt-journal
contracts plus a GameCarry native adapter.

A future action-backed runner will bind each lane selection to exact native
facts. These facts include the executable path, arguments, working directory,
environment, process lifecycle, output, exit status, and evidence. The runner
must admit the declared effect ceiling before it starts an effect.

GameCarry's AgentSpec CML instructs an agent to use the aggregate gate. It
references the CML identity instead of copying the lane list. Compiled CML and
admitted evidence can also feed graph, headless, search, and VFS views. Those
views help an agent find and understand the workflow. They do not become
execution, approval, or result authority.

### What admission means

Suppose an operator wants to publish release `A` to server `B`. A login alone
does not permit that operation. A matching approval string alone does not permit
it either.

Cafops accepts the attempt only after these checks succeed:

1. The authentication adapter reports one active, verified session.
2. Product policy grants that operator the required operations permission.
3. The approval names the same actor, plan, target, observation, artifacts, and
   effects.
4. Cafetera effect policy permits every effect on that exact target.

The result is a `BoundedAttemptPlan`. This record permits one adapter attempt
with one idempotency key. It does not state that the attempt started, completed,
or changed the server.

### What durable evidence means

Before an adapter starts, the native store publishes one exclusive claim. Two
processes cannot create two different histories for the same action and
idempotency key.

During the attempt, the store accepts events in sequence and stores artifacts by
their content digest. It rejects changed duplicates, symbolic links, unlisted
event files, obvious credentials, and machine-local paths.

At completion, the product validator checks the full action, effect, artifact,
actor, plan, approval, and output relationship. Cafetera then creates one
canonical terminal bundle that can rebuild the action result.

If a claim exists without a valid terminal bundle, a retry reports
`recovery-required`. This status means that Cafops must observe the target. It
does not mean that no effect occurred.

## What each layer owns

| Layer                           | Owns                                                                                                                        | Must not claim                                                                    |
| ------------------------------- | --------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------- |
| Product CML                     | Apps, relationships, intended origin and routes, requirements, and policy references                                        | Live server/provider state, credentials, or successful execution                  |
| Cafetera protocol               | Generic `Action`, `Artifact`, `Receipt`, canonical encoding, and lineage contracts                                          | GameCarry topology, product policy, credentials, or native execution              |
| Caf Cafops module               | Generic tool intent, desired/observed comparison, immutable plan bundle, candidate Action, and exact toolset effect ceiling | Product policy, approval, execution, receipts, or convergence                     |
| Pure GameCarry Ops core         | Product selections, component bindings, approval policy, backend inputs, and product evidence rules                         | Filesystem, process, network, provider, or secret authority                       |
| Authentication provider/adapter | Credential verification and the resulting operator identity                                                                 | Approval, effect permission, or execution                                         |
| Action host                     | Admission of verified identity and an exact approval, plus idempotency and lifecycle orchestration                          | Identity based only on a claimed actor, an effect outside the plan, or success    |
| Ansible/Pulumi adapter          | One bounded native attempt using exact generated inputs                                                                     | Permission, broader desired state, independent health, or a Caf receipt by itself |
| Native observer                 | File digests, nginx checks, HTTP/DNS/TLS observations, freshness, and provenance                                            | That an attempted change caused every observed fact                               |
| Product receipt validator       | A GameCarry outcome supported by exact generic action, effect, artifact, receipt, and observation evidence                  | Facts outside the cited evidence scope                                            |

## Ansible: first host backend

The first disposable-server proof will use generated, locked Ansible inputs for
bounded host work such as:

- admitting the expected Linux/nginx prerequisites;
- creating the product-owned release directories;
- transferring and verifying one immutable static release;
- installing the reviewed nginx site configuration;
- switching the active release atomically; and
- reloading nginx only after its native configuration check succeeds.

The authored infrastructure and operations CML contains no `command`, `shell`,
`argv`, SSH user, host path, or inventory bag. Test Strategy CML can name a
closed runner command label such as `pnpm`, but that label is not arbitrary
shell authority. The adapter owns fixed native commands and machine-local
bindings. Its generated playbook digest, inventory-binding digest, output, and
exit status become redacted evidence.

Ansible `check`/`diff` is a preview, not approval. Ansible reporting `ok` or
`changed` is not a health receipt. Cafops must separately verify deployed file
digests, nginx configuration, local Host-header responses, and external HTTPS
before it can say `verified`.

An earlier native tracer proved the preview boundary before host mutation. It
ran three fixed Caf Actions: nginx syntax, Ansible syntax, then Ansible
`--check --diff`. Each action needed its own valid terminal receipt before the
next action started. GameCarry removed that tracer on 2026-12-24 because current
Cafetera no longer has the preview-pipeline contracts it used. The required
order and the receipt rule stay as design input for a later replacement. See the
amendment in `docs/decisions/0008-gamecarry-ops-dogfood.md`.

The check-mode playbook hashes the immutable release archive but does not expand
it. Ansible predicts a destination directory during check mode but does not
create it. An archive task would then fail for a reason that cannot occur during
the approved apply. Expansion therefore remains a separate apply-stage effect.

This design uses Ansible for ecosystem leverage. Caf gains mature modules,
portable Linux behavior, readable diffs, and a direct manual fallback. Caf still
owns the security boundary, evidence model, and truthful outcome.

## Pulumi: optional provider backend

Pulumi is not required merely because Cafops is an operations tool. Add it only
when a real plan needs provider-managed resources, for example:

- creating or replacing the disposable/production host;
- DNS records;
- provider-managed certificates;
- object storage; or
- another reviewed cloud resource.

If added, Pulumi will receive a closed, generated projection of one approved
change plan. Its stack state and preview will be native backend evidence, not
authored CML, approval, or receipt truth. Provider IDs, account/zone
identifiers, credentials, and local state paths remain native bindings and
redacted observations.

DNS, TLS, host provisioning, and static release publication remain separate Caf
actions with separate effect scopes. A successful Pulumi operation must not
silently authorize the later Ansible deployment.

If the first production slice uses a pre-existing host and a smaller bounded
DNS/TLS adapter, Pulumi remains absent. We should not add it only to make the
architecture look more complete.

## Small native adapters

Native GameCarry code initially complements the generated backends instead of
reimplementing them. Its useful responsibilities are:

- resolve a symbolic secret at the last trusted boundary;
- calculate and compare file/artifact digests;
- validate native nginx configuration;
- make local and external HTTP/DNS/TLS observations;
- persist append-only events, immutable artifacts, and terminal receipts; and
- render the exact manual/debug procedure for an operator.

There is no public `run`, `exec`, `shell`, or arbitrary remote-command action. A
new native mutation requires its own closed input, effect ceiling, negative
fixtures, failure outcomes, independent postcondition check, and receipt
contract.

## Rules every backend must obey

An admitted backend must:

1. receive an exact plan, target, artifact set, and effect ceiling;
2. run only after an unexpired authenticated approval matches those exact
   values;
3. keep secrets out of CML, generated files, logs, events, artifacts, graph
   projections, and receipts;
4. emit append-only progress evidence without calling progress a terminal
   result;
5. preserve idempotency and report uncertainty after interruption instead of
   repeating a possibly completed effect blindly;
6. support an operator-readable native fallback using the same reviewed inputs;
7. allow independent postcondition observation; and
8. produce no `verified` or `rolled-back-and-verified` claim without the
   matching fresh evidence.

Cancellation means that a cancellation request was made. It does not prove an
Ansible/Pulumi process stopped before mutation, and it does not prove rollback.

## Current implementation status

| Capability                                                         | Current state                                        |
| ------------------------------------------------------------------ | ---------------------------------------------------- |
| GameCarry topology and operations CML                              | Implemented and deterministically validated          |
| Test Strategy CML for the local `ci:verify` topology               | Implemented as a descriptive, non-executing plan     |
| AgentSpec reference to the aggregate verification lane             | Implemented without copying the lane topology        |
| Test Action and native-lifecycle consumer conformance              | Implemented as deterministic in-memory candidates    |
| Native test execution, artifact commit, and receipt-journal commit | Not implemented; every GameCarry adapter is disabled |
| Desired state, target observation, and change planning             | Implemented as pure product-local Haxe               |
| Immutable toolset plan bundle and candidate Caf Action             | Implemented in Caf and proved by GameCarry CML       |
| Structural plan-bound approval candidate                           | Implemented as one input to authenticated admission  |
| Release archive, nginx, and Ansible preview generation             | Implemented as deterministic candidates              |
| Caf Action-backed nginx/Ansible preview tracer                     | Removed on 2026-12-24; Cafetera dropped its contract |
| Native preview receipts and immutable evidence                     | Removed with the test-only tracer                    |
| Digest-pinned Node stage-zero apply                                | Implemented as an explicit local bootstrap effect    |
| `cafops dev setup/inspect/plan/verify`                             | Implemented. Ambient PATH tools remain unverified    |
| Bounded Caf Action and target-scoped effect-policy admission       | Implemented as pure product-local Haxe               |
| Event, artifact, effect-receipt, and terminal-bundle validation    | Implemented with Cafetera protocol contracts         |
| Native exclusive claim and immutable action-run store              | Implemented. Full crash recovery remains GCOPS-8     |
| Public Cafops apply command and native mutation adapter            | Not implemented                                      |
| Ansible host apply                                                 | Not implemented                                      |
| Pulumi provider apply                                              | Not implemented and not yet required                 |
| Disposable server apply, second-apply proof, rollback, and destroy | Not implemented                                      |
| DNS/TLS staging and production cutover                             | Not implemented                                      |

## What may later belong in Cafetera

GameCarry is the proving ground, not the permanent owner of every generic
mechanic. There are two different routes, with different gates.

### Contributing one missing neutral contract

When one real GameCarry composition proves that Cafetera is missing a genuinely
neutral contract, the contract may be added directly through a focused Cafetera
pull request with fail-closed, product-neutral fixtures. This is a normal
dependency contribution, not extraction of the GameCarry framework. GameCarry
may consume it only after that Cafetera change is reviewed, green, merged, and
included in the exact dependency lock.

### Extracting GameCarry implementation

Moving existing GameCarry implementation and presenting it as a reusable
Cafetera operations module requires stronger proof. It needs:

- a second non-GameCarry product with a production-like disposable proof;
- a meaningful product or host variation;
- one additive schema evolution used by both products;
- the same canonical schema, planner, validator, outcome rules, and conformance
  corpus without product conditionals;
- a product-neutrality scan;
- a mechanical move that leaves a smaller GameCarry wrapper; and
- acceptance of the authority boundary by the Cafetera owner.

The Caf contribution now owns these proven generic contracts:

- `caf.cafops.toolset-intent@1`;
- `caf.cafops.plan-bundle@1`;
- `caf.action.cafops.apply-toolset@1`; and
- `caf.effect.toolset.publish`.

Later extraction candidates include:

- generic desired-state, observation, and change-plan relationships;
- plan/target/effect-bound approval and admitted attempt contracts;
- backend capability and effect-ceiling vocabulary;
- deterministic generated-artifact and lineage helpers;
- generic evidence, receipt, idempotency, recovery, and outcome validators; and
- the product-neutral conformance and failure-injection corpus.

Backend extraction is a separate decision from pure-core extraction. A generic
planner may move to Cafetera while GameCarry's Ansible, DNS, or TLS composition
stays here. A native adapter moves only after two products use the same adapter
contract and pass the same effect, receipt, failure, and idempotency tests.

## What remains GameCarry-owned

These are product or production decisions and do not become generic Cafetera
vocabulary:

- `gamecarry.f12.co`, `/`, `/download`, and application/deployable IDs;
- GameCarry release contents, channels, retention, signing, and health markers;
- selected tool versions and developer-environment policy;
- production host, provider, DNS, TLS, and secret bindings;
- provider and backend selection for a GameCarry environment;
- effect policy, approvers, maintenance windows, and rollback disposition;
- product runbooks, status wording, and incident decisions; and
- Beads task state and GameCarry evidence retention.

## Contribution and extraction process

Both routes use a dedicated Cafetera worktree, tracked Cafetera Bead, and
private-repository pull request. They must not add a GameCarry domain, route,
ID, tool version, provider choice, path, policy, or diagnostic to generic
Cafetera contracts.

After the Cafetera PR is reviewed, green, and merged, GameCarry updates its
exact Cafetera commit/tree lock, reruns the neutral compatibility fixture and
affected product gates, and removes any superseded local bridge or duplicate. A
sibling checkout path or unmerged branch never becomes durable identity.

Until then, keep the implementation product-named as GameCarry Ops with the
`cafops` executable. Designing for extraction means preserving clean authority
seams and conformance tests; it does not mean publishing a generic framework
before repeated use proves one.
