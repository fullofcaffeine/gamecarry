# Caf local environment mirrors: Oracle disposition

- **Request:** `orq_20260810T024855Z_2821bbb9`
- **Consultation:** GPT-5.6 Pro planning review
- **Local processor:** `gpt-5.6-sol` at `xhigh`
- **Decision record:** `docs/decisions/0011-local-environment-mirrors.md`
- **Tracked task:** `gc-d5s.4.2.16`
- **Disposition:** Retain the core model with narrower modules and stronger
  safety boundaries. Keep ADR 0011 Proposed.

## Why this review matters

GameCarry needs named local environments that reuse the same desired system as
staging and production. The design must not copy production authority into a
developer machine.

The Oracle agreed with the main separation:

```text
desired infrastructure -> destination realization and plan
immutable release       -> destination promotion plan
selected live data      -> export, sanitize, and import
machine snapshot        -> adapter-scoped recovery evidence
```

The response also found three missing boundaries. A native target binding is not
an authored provider candidate. Effect approval is not exact plan approval. A
lexical secret scan is not sanitization proof.

## Local baseline

The reconciliation used the current working trees, not only the submitted
bundle:

- GameCarry HEAD is `dc313bc74b59f54132cddf83dba3856be5c07946`.
- Cafetera HEAD is `6e27e1e8eac00298d3da65a4bc88d4014a002163`.
- The GameCarry source lock selects that Cafetera commit and tree
  `e1dd9dd546254031515c7742a15542edd3437241`.
- The legacy reference HEAD is `d4f3bd8933eccb3ca8d7073ae679281a4e8bf42d`.

All three repositories contain unrelated working-tree changes. This
reconciliation did not edit Cafetera or the legacy reference repository.

The live sources establish these facts:

- `InfraProfile` owns no-effect requirement references. It does not own provider
  resources or current status.
- `InfraProviderBinding` records provider-family candidate compatibility. It
  does not select a native adapter or target.
- The Ops intent family already owns deploy, health, rollback, and build
  planning references.
- Cafetera already owns the `Action`, `Artifact`, `EffectReceipt`, `Receipt`,
  generated-lineage, artifact-store, and evidence-store contracts.
- GameCarry already has product-local desired-state, target-observation,
  change-plan, and exact plan-approval types.
- Cafetera does not yet prove a complete provider-backed environment lifecycle
  or durable interrupted-attempt recovery.
- The legacy repository proves demand for readable `dev` and `prod` stacks. It
  also shows why provider values, paths, commands, and environment-secret keys
  must not become reusable authored truth.

## Oracle claim matrix

`Retained` means that live evidence supports the recommendation now. `Deferred`
means that the direction is useful but the exact contract lacks proof.
`Owner decision` means that repository evidence cannot select the product
policy. `Rejected` means that the response conflicts with durable evidence.

| ID  | Class          | Oracle claim                                                                                                                                               | Local disposition and consequence                                                                                                                                  |
| --- | -------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| C1  | Retained       | Desired infrastructure, release promotion, state transfer, and machine snapshots are separate authorities.                                                 | ADR 0011 keeps four separate meanings of mirror. No generic bidirectional `sync` action is allowed.                                                                |
| C2  | Retained       | A native realization binding is not `caf.infra.provider-binding@1`.                                                                                        | The ADR now names the native record separately. The existing provider-binding schema remains candidate-only.                                                       |
| C3  | Retained       | Extract the existing target-planning relationship before the environment module.                                                                           | The first proposed Cafetera change covers desired state, observation, change plan, and exact plan approval. It requires a separate Cafetera Bead and pull request. |
| C4  | Retained       | Keep environment, promotion, and state transfer in separate modules.                                                                                       | The ADR now separates these owners. This limits environment authority and avoids data-exfiltration vocabulary in the lifecycle module.                             |
| C5  | Retained       | Reuse existing Cafetera protocol, Ops intent, lineage, and evidence contracts unchanged.                                                                   | New modules compose with these contracts. They do not create new receipt or evidence frameworks.                                                                   |
| C6  | Retained       | Observation presence, freshness, unsupported capability, and contradiction are different conditions.                                                       | Presence can be present, absent, or unreachable. Timestamps determine freshness. Contradictory facts invalidate the observation.                                   |
| C7  | Retained       | Plan approval must bind the current plan, target, observation, artifacts, effects, and expiry.                                                             | GameCarry already proves this pure relationship. The admission requirement in C8 adds single-request use and recovery rules.                                       |
| C8  | Retained       | Approval replay safety also needs durable attempt admission.                                                                                               | The lifecycle now revalidates identity and freshness, then admits the exact action digest and idempotency key before effects.                                      |
| C9  | Deferred       | Add `caf.target.attempt-admission@1` with the response's exact fields.                                                                                     | The safety requirement is retained. The schema name, storage owner, recovery states, and journal design wait for the native adapter proof.                         |
| C10 | Retained       | A complete Linux VM is the first authoritative local proof for GameCarry's supported host lifecycle.                                                       | The claim is limited to the single-host Linux lifecycle. It does not claim provider or production parity.                                                          |
| C11 | Deferred       | Use Lima first, then an optional container adapter and a remote provider adapter.                                                                          | Lima is the leading macOS adapter. Final selection requires a pinned image and a complete fixture. Container and remote adapters remain later work.                |
| C12 | Retained       | Snapshot evidence is adapter-scoped and is not a promotion artifact.                                                                                       | Cafetera can standardize evidence and reset binding. It does not claim portable snapshot semantics from one adapter.                                               |
| C13 | Retained       | Production data safety needs closed schemas and exhaustive field classification.                                                                           | Sensitive-value scans and canaries remain defense in depth. They cannot replace classification or transformation coverage.                                         |
| C14 | Deferred       | Adopt the response's exact promotion and state-transfer field sets.                                                                                        | The field lists are design input only. Synthetic fixtures and a dedicated Cafetera review must prove the smallest closed schemas.                                  |
| C15 | Retained       | Prove local VM lifecycle before remote staging. Prove synthetic state transfer before a production source.                                                 | The ADR sequence now enforces both gates. Production mutation remains blocked.                                                                                     |
| C16 | Owner decision | Rename `local-prod-mirror` to `local-prod-shape`.                                                                                                          | The new name reduces parity risk, but product terminology belongs to the repository owner.                                                                         |
| C17 | Owner decision | Make production reset and destroy impossible in the first version.                                                                                         | The ADR adds a hard stop unless the owner accepts a separate safety design. It does not silently settle this policy.                                               |
| C18 | Owner decision | Select the production OS, image provenance, local TLS scope, data classes, transforms, encryption, retention, remote provider, and rollback-safe failures. | No implementation can infer these choices from repository structure. The ADR lists them as open decisions.                                                         |
| C19 | Rejected       | The response says that the planning review used GPT-5.6 Sol.                                                                                               | The ledger proves selected and observed model `Pro` under `chatgpt-pro-control-v1`. GPT-5.6 Sol is the local reconciliation processor.                             |
| C20 | Deferred       | The proposed schema names and complete field lists are implementation-ready.                                                                               | They are useful hypotheses, not accepted repository contracts. Current evidence has no environment adapter or second native snapshot implementation.               |

## Integrated conclusion

The proposed mental model is sound. ADR 0011 now describes progressive proof,
not a finished environment framework.

The locally retained plan order is:

1. Extract the neutral target-planning seam in an isolated Cafetera worktree.
2. Prove exact attempt admission and interrupted-run recovery.
3. Add the small environment semantic module and pure conformance fixtures.
4. Pin the merged Cafetera revision in GameCarry.
5. Prove the Lima-backed single-host lifecycle for `local-staging`.
6. Add the optional container adapter with explicit unsupported results.
7. Prove immutable release promotion before remote provider effects.
8. Prove remote staging before any production plan.
9. Prove state transfer with synthetic data before any production source.
10. Stop for the listed owner decisions before production data or mutation.

This sequence does not authorize implementation in this reconciliation. Each
Cafetera change requires its own Bead, isolated worktree, private pull request,
local evidence, merge, and exact GameCarry source-lock update.

## Verification and unresolved gaps

The local reconciliation checked the response against these source owners:

- `docs/decisions/0008-gamecarry-ops-dogfood.md` and the current
  `packages/gamecarry-ops-hx` planning types.
- Cafetera infrastructure profile, provider binding, Ops intent, effect policy,
  protocol, receipt, action-event, backup, and evidence-store sources.
- The legacy infrastructure CML, workspace CML, and go-live runbook.

The response binding matches the request:

- prompt SHA-256:
  `3e22af01d84861264cfb935b7197703aecd35da3185087443449628b73ed77c7`.
- bundle SHA-256:
  `199c7f6d02ef8b09154481635a993f0395cdf81ab48240e685c7d5f68d5cf106`.
- The selected and observed Oracle model is `Pro`.
- The completion sentinel is present for the exact request and prompt-body
  digest.

No VM, container, provider, data transfer, deployment, or production action ran
during this reconciliation. No Cafetera code changed.

The reconciliation ran these documentation checks:

- Focused Prettier check for the disposition, ADR 0011, and the ADR index:
  passed.
- Read-only existence checks for the cited GameCarry, Cafetera, and legacy
  source owners: passed.
- Pragmatic Simple English pattern check for the disposition: passed.
- `git diff --check`: passed.

These checks prove formatting, source-reference availability, and patch
whitespace only. The proposed VM, adapter, promotion, and state-transfer tests
did not run because no implementation exists in this task.

The following evidence remains absent:

- Accepted target-planning and environment schemas in Cafetera.
- Persistent attempt admission and interrupted-run recovery.
- A complete VM create, apply, reapply, reboot, rollback, restore, and destroy
  cycle.
- A promotion implementation.
- Synthetic or production state-transfer evidence.
- Decisions for the product policies listed in ADR 0011.

Therefore ADR 0011 remains Proposed.
