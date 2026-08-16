# ADR 0011: Realize one infrastructure definition across local, staging, and production

- **Status:** Proposed
- **Date:** 2026-08-09
- **Decision owner:** GameCarry operations composition and Cafetera
  infrastructure integration
- **Tracked by:** `gc-d5s.4.2.16`, with upstream Cafetera work under
  `cafetera-qp77`
- **Review:** GPT-5.6 Pro Oracle plan reconciled in
  `docs/oracle/caf-local-environment-mirrors-disposition.md`

## Why this decision exists

GameCarry needs to test a complete deployment before it changes a public server.
A developer must be able to create a production-shaped environment on the local
machine, deploy the same release and nginx configuration, inspect the result,
repeat the deployment without changes, inject failures, restore a baseline, and
remove the environment.

This local environment is more than a throwaway test fixture. It is a normal
realization of the same infrastructure description that supports staging and
production. The intended experience resembles Minikube: users can create and
operate named, isolated environments without manually assembling every machine
or service.

Caf does not need Kubernetes to provide that experience. The useful Minikube
idea is the managed local environment, not the Kubernetes implementation.

The design must also explain what it means to copy production locally and to
promote local work into production. Copying infrastructure intent, immutable
release bytes, live data, secrets, and a running machine are different actions.
Treating them as one generic `sync` operation can expose production data or
replace the wrong environment.

## Decision summary

GameCarry defines its application and infrastructure requirements once. Named
environment instances reuse that definition with separate native bindings:

```text
GameCarry system and infrastructure intent
    |
    +-- local-fast          -> container smoke binding
    +-- local-staging       -> complete local Linux VM binding
    +-- local-prod-mirror   -> complete local Linux VM binding
    +-- remote-staging      -> disposable remote-host binding
    +-- production          -> production-host binding
```

The common definition owns the logical services, routes, release requirements,
health expectations, rollback requirements, and allowed effects. A binding owns
the actual VM, container, provider project, host address, allocated port,
filesystem path, and credential resolver.

Cafetera keeps its existing action, artifact, receipt, infrastructure-profile,
provider-binding-candidate, operations-intent, effect-policy, generated-lineage,
and evidence contracts. New reusable work is split into exact target planning,
environment semantics and native realization evidence, artifact promotion, and
state transfer. GameCarry owns its named environment instances, product routes,
data classifications, release policy, promotion rules, production approvals, and
operator choices.

## The four things that people call a mirror

### Desired-infrastructure mirror

A desired-infrastructure mirror applies the same logical system to another
environment binding.

```text
one reviewed GameCarry system definition
+ local VM binding
-> a local production-shaped environment
```

This is the default meaning of `local-prod-mirror`. Caf plans the destination
from reviewed source intent. It does not copy provider output or a running
production machine.

### Release mirror

A release mirror uses the same immutable artifact in more than one environment.
The artifact digest stays unchanged through promotion.

```text
release digest A
-> verify in local-staging
-> verify in remote-staging
-> approve digest A for production
-> deploy digest A to production
```

Promotion creates a new destination plan. A successful local receipt supports
the production decision, but it does not authorize production or prove that
production works.

### Data mirror

A data mirror exports selected live state, transforms it under a reviewed data
policy, and imports it into another environment.

```text
read-only logical source export
-> classify fields
-> drop, replace, synthesize, or keyed-pseudonymize admitted values
-> validate the export schema
-> encrypt and digest the artifact
-> approve the destination import
-> import into an isolated destination
-> inspect the destination independently
```

Production-to-local data transfer is read-only at the production source. The
default policy rejects personal data, authentication state, payment data,
private object bytes, provider identifiers, and secrets. A product-owned policy
can admit a smaller classified subset with exact transformations.

If a native snapshot API creates locks, metadata, or provider resources, those
effects must be declared and admitted separately. The resulting export does not
inherit a read-only classification from its later data access.

Local-to-production data transfer is not a reverse form of the same operation.
The normal promotion path moves application releases, database migrations,
schemas, configuration intent, and reviewed seed packages. It does not upload a
local database. Product data can enter production only through a separate typed
import contract and production approval.

### Machine clone

A machine clone copies a VM disk, provider image, memory snapshot, or similar
runtime state. This is not the normal environment-promotion mechanism.

Local snapshots are useful for fast reset and failure recovery inside one
binding. Their native image IDs and paths remain binding state. A snapshot does
not become portable infrastructure truth, and Caf does not promote a local VM
snapshot directly into production.

## Semantic model

The first reusable Cafetera surface needs small closed models that compose with
the contracts that already exist. It must not become a second infrastructure,
operations, receipt, or evidence framework.

### Environment template

In the first version, an environment template is a conceptual role, not a new
schema. The reviewed product, infrastructure profile, and operations-intent
graph already identifies the shared desired system. A later ref-only alias can
group these records if repeated authoring proves that the extra object helps.

### Environment instance

An environment instance gives one use of the template a stable semantic name.
The initial postures are:

- local development;
- local staging;
- local production mirror;
- remote staging; and
- production.

The posture controls policy defaults. It does not report that an environment
exists or works. A separate closed lifecycle class records whether an instance
is disposable or persistent. Posture alone never authorizes reset or destroy.

### Native realization binding

A native realization binding records a selected adapter and exact target. It can
refer to a local VM, local container host, isolated remote provider project,
staging host, or production host.

This binding is not Cafetera's existing `caf.infra.provider-binding@1`. That
existing authored schema records provider-family candidate satisfaction only. It
does not select an adapter, provider resource, or current native target.

The binding is not authored infrastructure truth. Machine-local binding data
belongs under `.caf/bindings` or another native owner. Durable plans bind its
stable identity and observed target fingerprint, not its local file path. A
generic native binding record cites exact evidence digests. Adapter-specific
evidence owns VM IDs, addresses, ports, SSH users, and other native facts.

### Environment observation

An environment observation records what a read-only adapter found. It includes
the binding record, target fingerprint, observation time, validity window,
mutable fact-set digest, relevant resource facts, and evidence artifact digests.

An observation can establish that a target is present, absent, or unreachable.
Freshness is a later judgment from its validity window. Conformance and
difference evaluation report unsupported capabilities. Contradictory native
facts invalidate the observation. CML never fills in an observation merely
because the desired definition asks for a resource.

### Environment difference

An environment difference compares two typed inputs:

- desired intent against one observed environment;
- the same desired intent against two observed environments; or
- two immutable release or data artifacts.

The difference reports semantic drift, declared intentional binding differences,
policy differences, unsupported comparisons, and blocked comparisons. It never
hides security-relevant differences or silently equates different secrets,
provider identities, public addresses, or freshness windows.

### Promotion plan

A promotion plan proposes one immutable artifact for another environment. It
binds the source verification evidence, destination observation, destination
change plan, target fingerprint, artifact digest, effect set, approval policy,
and expiry.

Promotion never means “repeat the source command against production.” Caf
replans the destination and requests a new approval.

### State export and import

State export and import use separate schemas and actions. An export binds the
source, selection, classification, transformation policy, schema, encryption,
digest, expiry, and permitted destination classes. An import binds that exact
artifact to a compatible destination plan and fresh destination observation.

The import validator rejects incomplete field classification, missing
transformation evidence, a wrong destination class, schema incompatibility, an
expired artifact, a digest mismatch, and an unapproved production destination.
Sensitive-value scans and canaries add defense in depth. They do not replace
complete classification, transformation coverage, or closed-schema validation.

## Illustrative CML-HX

The following source is a design example. The exact tags do not exist yet and
must not be copied into GameCarry before Cafetera accepts the reusable contract.

```haxe
class GameCarryEnvironments {
  public static function cml() return
    <environmentInstances
      id="gamecarry:environment-instances:main"
      subjectRef="gamecarry:system:main"
      infraProfileRef="gamecarry:infra-profile:single-host">

      <environment
        id="gamecarry:environment:local-fast"
        posture={LocalDevelopment}
        bindingRequirementRef="caf:binding-requirement:container-smoke" />

      <environment
        id="gamecarry:environment:local-staging"
        posture={LocalStaging}
        bindingRequirementRef="caf:binding-requirement:complete-linux-vm"
        dataPolicyRef="gamecarry:data-policy:synthetic" />

      <environment
        id="gamecarry:environment:local-prod-mirror"
        posture={LocalProductionMirror}
        bindingRequirementRef="caf:binding-requirement:complete-linux-vm"
        dataPolicyRef="gamecarry:data-policy:sanitized-production-export" />

      <environment
        id="gamecarry:environment:remote-staging"
        posture={RemoteStaging}
        bindingRequirementRef="caf:binding-requirement:disposable-remote-host" />

      <environment
        id="gamecarry:environment:production"
        posture={Production}
        bindingRequirementRef="caf:binding-requirement:production-host"
        effectPolicyRef="gamecarry:effect-policy:production" />
    </environmentInstances>;
}
```

The authored source names stable relationships and policies. It does not name
Lima, Docker, an IP address, a VM identifier, a host port, an SSH user, a
provider account, a secret value, or a local path.

## Native backend plan

### Fast container lane

The container lane gives fast feedback for:

- release archive extraction;
- nginx configuration and static route behavior;
- application and service connectivity;
- generated Ansible syntax or bounded container-compatible roles; and
- basic health and redaction checks.

This lane cannot prove complete host behavior. Containers share a kernel and
often omit a normal init system, host package lifecycle, firewall behavior,
reboot behavior, and realistic SSH boundaries.

### Complete local VM lane

The complete local VM is the authoritative local integration proof for the
supported single-host Linux lifecycle. The first macOS adapter will evaluate
Lima because it supports Linux templates, port forwarding, filesystem sharing,
SSH access, and snapshots.

The reusable Caf contract does not mention Lima. A later native adapter can use
QEMU, libvirt, WSL2, another VM manager, or a remote disposable provider.

The first GameCarry VM must match the selected production operating-system
family and architecture where practical. It must exercise:

- machine creation from a pinned image digest;
- target inspection and fingerprinting;
- Ansible preview and apply;
- package installation;
- nginx installation and reload;
- immutable release staging and atomic publication;
- local HTTP probes for `/` and `/download`;
- a second apply with zero mutations;
- reboot or service restart behavior;
- failure injection;
- rollback from a captured baseline;
- snapshot and reset behavior; and
- scoped destroy with independent absence observation.

This VM does not prove provider networking, public DNS, public certificate
issuance, provider firewalls, production performance, provider identity,
production secrets, external integrations, or provider-specific failure modes.
Remote staging must prove the applicable properties separately.

### Remote staging and production lanes

Remote staging and production use the same desired system. They use separate
bindings, observations, credentials, approval policies, and inventories.

The Ansible inventory is generated from one environment binding at a time. The
production operation cannot load a combined staging-and-production inventory.
This reduces accidental cross-environment mutation.

## User workflow

The intended command surface is illustrative:

```text
caf env create gamecarry/local-staging
caf env plan gamecarry/local-staging
caf env apply gamecarry/local-staging \
  --plan <plan-digest> \
  --approval <approval-ref>
caf env verify gamecarry/local-staging
caf env diff gamecarry/local-staging gamecarry/production
caf env reset gamecarry/local-staging --snapshot <snapshot-ref>
caf env destroy gamecarry/local-staging \
  --plan <plan-digest> \
  --approval <approval-ref>
```

Release promotion remains a separate operation:

```text
caf release promote \
  --from gamecarry/local-staging \
  --to gamecarry/remote-staging \
  --artifact <release-digest>
```

Production data mirroring remains explicit:

```text
caf data export \
  --from gamecarry/production \
  --policy gamecarry/sanitized-development

caf data import \
  --to gamecarry/local-prod-mirror \
  --artifact <export-digest>
```

The plan command shows the exact plan digest, observation digest, and target
fingerprint. Apply and destroy consume that exact plan and fail if the binding,
target, observation, artifact set, or effects require replanning. Diff either
consumes supplied fresh observation digests or performs read-only observation
before comparison. These commands lower into closed typed actions. They do not
expose a public `shell`, `run`, `exec`, or arbitrary remote-command action.

## Lifecycle and evidence

Each environment operation follows the same truthful sequence:

```text
authored intent
-> native read-only observation
-> deterministic change plan
-> preview and policy checks
-> exact plan-bound approval when effects exist
-> revalidate binding identity, target fingerprint, and observation freshness
-> atomically admit the exact action digest and idempotency key
-> bounded native action
-> append-only events and immutable artifacts
-> terminal receipt
-> independent postcondition observation
-> validated outcome
```

Create, apply, verify, snapshot, export, import, promote, reset, rollback, and
destroy are distinct action kinds. Success in one action cannot stand in for
another action. A CLI can expose `remove` as an alias, but policy and receipts
use `destroy` for the destructive semantic action.

The local backend must retain the same evidence discipline as production. A VM
manager exit code does not prove that the guest booted. An Ansible exit code
does not prove the website works. A snapshot command does not prove that the
snapshot can be restored.

## Secrets and environment identity

Each environment resolves its own symbolic secret references. A production
secret is never copied into local storage through environment mirroring.

Local development uses synthetic or developer-scoped credentials. Local
production mirrors use safe substitute credentials. Remote staging and
production use separate least-privilege native resolvers.

The following values cannot enter the reusable authored environment schema:

- raw credentials or credential-bearing URLs;
- provider account, project, zone, or resource identifiers;
- machine IDs, IP addresses, allocated ports, or SSH users;
- VM image paths, socket paths, or host filesystem paths;
- observed status, process IDs, logs, stdout, stderr, or exit codes; and
- generated provider output or graph projections as truth.

## Networking and public names

The product CML can own the intended public origin `gamecarry.f12.co` and its
routes. A local binding must not claim that public DNS name.

A local adapter allocates a safe host port or private address and records that
fact in an observation. Local health probes use the observed endpoint with the
intended HTTP `Host` value. The test does not edit public DNS and does not need
a fixed host port in CML.

Local TLS can use a local trust adapter or can remain an explicit unsupported
claim in the first slice. Remote staging must prove public DNS and TLS before
production cutover.

## Drift and parity

Caf must make differences visible rather than promise that local and production
are identical.

The environment difference report separates:

- semantic parity: the same services, routes, release, operation rules, and
  required capabilities;
- deliberate binding differences: provider, machine identity, address,
  credential resolver, and local port;
- policy differences: stronger production approval, retention, and exposure
  rules;
- unsupported parity: behavior that the selected local backend cannot prove; and
- actual drift: a desired or observed difference that requires action.

The report cites exact observations and their freshness. It remains a derived
view and cannot authorize a change.

## Cafetera and GameCarry ownership

The first reusable work is split across focused Cafetera owners:

- a target-planning module for desired state, target observation, change plans,
  and exact plan-bound approval;
- an environment module for instances, postures, lifecycle classes, binding
  requirements, native-binding evidence, observations, differences, adapter
  conformance, snapshot evidence, reset binding, and lifecycle outcomes;
- a promotion module for immutable-artifact destination plans; and
- a separate state-transfer module for export, sanitization, package,
  compatibility, and import plans.

These modules reuse Cafetera's existing protocol envelopes, infrastructure
profiles, provider-binding candidates, operations intents, effect policy,
generated lineage, and artifact/evidence stores. They do not duplicate them.
Snapshot capability is adapter-scoped in the first version. Cafetera
standardizes its evidence and reset binding, not snapshot portability.

GameCarry permanently owns:

- its application and service relationships;
- `gamecarry.f12.co`, `/`, and `/download`;
- its selected environment instances;
- its data classes and allowed export fields;
- its release, rollout, retention, and promotion policy;
- its production target bindings and credentials;
- its approvers and approval windows; and
- its health meaning and operator decisions.

Every reusable change must use a dedicated Cafetera worktree, Bead, private pull
request, and local acceptance evidence. GameCarry consumes only the exact merged
Cafetera commit and tree digest.

## Implementation sequence

1. Reconcile this proposal and keep it Proposed until the missing contracts and
   owner choices have evidence.
2. Extract the proven product-neutral target-planning seam through a dedicated
   Cafetera worktree, Bead, and focused pull request.
3. Add durable attempt admission and interrupted-run recovery before a real
   mutating adapter. Exact same-request recovery can reuse an admission. A
   different action digest or idempotency key must fail.
4. Add the smallest environment semantic module with pure conformance fixtures.
   Do not add promotion or state-transfer authority to this module.
5. Pin the merged Cafetera revision in GameCarry and declare all named
   environments. Implement only `local-staging` at this stage.
6. Add a bounded adapter contract and fake adapter, then add the Lima-backed
   complete Linux VM adapter.
7. Prove create, inspect, apply, verify, no-change reapply, snapshot, real
   reset/restore, rollback, and destroy against a GameCarry static release.
8. Add the optional container adapter with explicit unsupported-capability
   results. It does not satisfy the complete-host gate.
9. Add immutable-artifact promotion and prove it across local environments
   before remote provider effects.
10. Prove remote staging with separate identity, credentials, failure, rollback,
    destroy, and independent absence observation.
11. Add state transfer with synthetic data only. Connect no production source
    before GameCarry accepts exact classifications, transforms, encryption,
    retention, and destination policy.
12. Permit a sanitized production export proof and production planning only
    after all applicable earlier evidence and owner decisions are accepted.

Each Cafetera step lands before the corresponding GameCarry integration. A
GameCarry-local generic framework is not an acceptable shortcut.

## Proving tests

The finite test matrix must cover:

- identical canonical environment bytes across repeated compiles;
- one shared template with several independent environment instances;
- local bindings that do not enter durable semantic identity;
- a pinned VM image and backend version;
- container limitations reported as unsupported rather than passed;
- environment creation interruption and safe retry;
- target-fingerprint drift between plan and apply;
- exact release digest across local, staging, and production plans;
- second apply with no filesystem, package, service, or release mutation;
- source and destination observations before data transfer;
- production export with admitted logical read-only source effects, plus any
  separately declared native snapshot effects;
- every source field classified and every admitted non-public field transformed;
- rejection of unclassified, transformed-but-prohibited, and unexpected output
  fields;
- rejection of a mismatched transformer implementation or pseudonymization key
  domain;
- rejection when canary scans are clean but classification proof is incomplete;
- rejection of raw secrets, tokens, private keys, provider IDs, and personal
  data canaries;
- deterministic sanitization output and schema compatibility;
- rejection of an export for the wrong destination class;
- rejection of local database upload to production;
- snapshot creation followed by a real restore proof;
- failures before and after release publication;
- independently observed rollback;
- exact-scope destroy and independent absence observation;
- stale, mismatched, or expired approvals;
- persisted admission that rejects the same approval with a different action
  digest or idempotency key;
- receipt, effect, artifact, observation, and target mismatch;
- cold and warm compiler behavior; and
- Linux and macOS local-host coverage before a portability claim.

## Hard stops

Stop the design or implementation if it requires:

- one generic bidirectional `sync` action;
- an arbitrary shell or remote-command field;
- production credentials inside a local mirror;
- raw production data without an accepted classification and sanitization
  policy;
- direct promotion of a VM disk or snapshot into production;
- copying provider output into authored CML;
- treating local success as production approval or health proof;
- applying against more than one environment inventory at a time;
- destructive reset or destroy without exact disposable-target proof;
- data import without schema and destination compatibility evidence;
- a process exit code as the terminal infrastructure claim;
- GameCarry-specific environment mechanics inside a reusable Cafetera module;
- using `caf.infra.provider-binding@1` as a selected runtime target;
- resolving a different binding or target after approval;
- applying any plan other than the exact approved plan digest;
- treating a sensitive-value scan as sanitization proof;
- reusing one approval for a different action request;
- claiming snapshot portability from one adapter; or
- production reset or destroy in the first implementation without an explicit
  owner decision and a separate safety design.

## Alternatives rejected

### Containers only

Containers are fast but do not prove the complete host lifecycle. They remain a
useful partial lane, not the only local infrastructure backend.

### Separate copied configuration for every environment

Copied environment files drift and hide which differences are intentional. One
shared desired system with explicit environment policies and bindings makes
those differences reviewable.

### Clone the running production machine

The clone contains provider identity, secrets, machine-specific state, and
possibly sensitive data. It is not a safe promotion or development mechanism.

### Put Lima, Docker, Ansible, or a cloud provider in the generic CML schema

These tools are replaceable native backends. The reusable CML describes
capabilities and evidence requirements. A binding selects the tool.

### Treat Ansible inventory as the environment authority

Ansible inventory is a generated native input. It identifies the hosts for one
attempt, but it does not own product topology, approval, evidence, or health.

## Open owner decisions

- Keep `local-prod-mirror`, or use `local-prod-shape` to avoid a parity claim.
- Confirm that production reset and destroy remain impossible in the first
  implementation.
- Select the production operating-system family, architecture, VM image source,
  and image-pinning rule.
- Require local TLS in the first VM gate, or record it as unsupported.
- Define the product data classes and exact fields that can leave production.
- Select the allowed transforms, encryption and key resolver, retention, and
  destination policy for exported packages.
- Decide whether any product-data import to production is needed at all.
- Select the remote-staging provider and timing.
- Classify deployment and migration failures as rollback-safe or manual hold.

This ADR remains Proposed. The Oracle response is reconciled and recorded, but
the repository still lacks accepted reusable environment schemas, attempt
admission, a complete VM lifecycle proof, promotion, state transfer, and the
listed owner decisions.
