# Cafops devbox apply Oracle disposition

This record reconciles Oracle request `orq_20260815T025549Z_88ccfe20`. The
request reviewed the design for Bead `gc-d5s.4.2.6.2`.

The Oracle response is advisory evidence. GameCarry source, Cafetera source
locks, tests, and Beads remain authoritative.

## Local baseline

GameCarry commit `e758eeb7412f85ac3808261ad42c34e3378f367b` is the current
branch base. The Oracle inspected this exact GameCarry commit.

The Oracle also inspected Cafetera commit
`3b8cbe25c20e9be7853559b8c5b3e354cfa1b0e0`. GameCarry now pins the later
reviewed Cafetera merge commit `61433c4f8822177262197d79b1cb00df65048d2d` and
tree `4c0d3a7f4a74d983de45652996672ac17ad5d5ea`.

This Caf selection includes the generic tool intent, exact authority planner,
immutable plan bundle, and candidate Action. Caf also owns the reusable
`caf.effect.toolset.publish` effect. GameCarry still owns the tool selections,
target, operator policy, approval window, native adapter, and outcome.

This Cafetera mismatch does not invalidate the product-local plan. However,
GameCarry must validate every reused Caf contract against its pinned revision.

The current devbox flow is read-only after stage zero. It can inspect Node and
create desired-state and change-plan artifacts. It cannot safely install the
remaining tools.

The local source inspection found these authority gaps:

- A missing system tool becomes `ManualPrerequisite`.
- The generic planner still converts that difference into `Apply`.
- The desired plan gives every change the broad
  `caf.effect.gamecarry.devbox.mutate` effect.
- The observation digest includes `observedAt`, so unchanged state gets a new
  digest.
- Action ownership uses only the action ID and idempotency key.
- A different action can mutate the same target at the same time.
- The installed launcher inherits `NODE_OPTIONS` and `NODE_PATH`.
- The root `postinstall` hook runs `lix download`.
- The Beads lock reader validates the binary digest but does not return it.
- Production state and bootstrap roots can come from environment variables.
- Filesystem checks reject links, but they do not prove the owner and modes.

These findings reproduce the material Oracle claims against the current branch.
No build or runtime test ran during this reconciliation.

## Oracle claim matrix

| Oracle claim                                                                 | Local disposition                            | Evidence and consequence                                                                                                |
| ---------------------------------------------------------------------------- | -------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------- |
| Use `NoChange`, `Blocked`, and `Apply` for devbox planning.                  | Retained                                     | A manual prerequisite currently reaches generic apply. A blocked result must never create an action.                    |
| Store one immutable plan bundle and bind its digest to the action.           | Retained                                     | The current report keeps digests, but it cannot rehydrate the exact native operations.                                  |
| Replace the broad devbox effect with one managed-tool publication effect.    | Retained                                     | The new apply path needs one closed action and one exact effect ceiling.                                                |
| Add a target-wide native lease.                                              | Retained                                     | The action store stops duplicate actions only. It does not serialize different plans for one target.                    |
| Use a timestamp-free state digest for preconditions.                         | Retained                                     | Fresh observations need comparable semantic state without losing their separate evidence timestamps.                    |
| Keep Node in stage zero. Manage pnpm, Lix, Haxe, and Beads in one release.   | Retained with qualification                  | Each tool still needs exact artifact, installed-tree, entrypoint, and provenance identities.                            |
| Keep Git as a trusted system prerequisite.                                   | Retained with qualification                  | `Present` is insufficient. macOS and Linux need finite, platform-specific Git policies.                                 |
| Keep workspace dependency installation outside this effect.                  | Retained                                     | Ordinary `pnpm install` invokes the root `postinstall` hook and starts Lix.                                             |
| A successful installer can emit `converged`.                                 | Rejected                                     | The apply result can say `effects-completed`. Only a later fresh `dev verify` can say `converged`.                      |
| Reuse Caf Action, evidence, and receipt contracts without a Cafetera change. | Retained with qualification                  | The product seam fits those contracts. Tests must use the exact pinned Cafetera revision.                               |
| Add an enrolled encrypted Ed25519 key and a fresh TTY challenge.             | Retained as the preferred interactive design | This is stronger than an actor string. Its exact threat model and reset policy need an owner decision.                  |
| Require a VM mirror before GCOPS-5B can close.                               | Rejected                                     | A VM is a later backend and consumer. It does not replace local-host authority proof.                                   |
| Implement every proposed schema and module in one change.                    | Rejected                                     | The module list is a design inventory. Implementation will use small vertical slices with proving tests.                |
| Let `dev plan` write immutable planning evidence.                            | Retained with qualification                  | The command remains target-read-only. Documentation must state that it writes content-addressed control-plane evidence. |
| Recovery can retry an incomplete action.                                     | Rejected                                     | Recovery observes and records. It never repeats a native effect.                                                        |
| Add a separate workspace mutation effect now.                                | Deferred                                     | GCOPS-5B manages the six tool identities only. Workspace realization needs its own task and contract.                   |
| Add hardware-backed user presence now.                                       | Deferred                                     | It becomes necessary only if hostile same-user code enters the accepted threat model.                                   |

## Integrated conclusion

GCOPS-5B will use one product-local, exact-plan devbox action. It will not add a
generic command runner, package-manager API, or second bootstrap authority.

The work will use four bounded implementation slices:

1. Add blocked planning, stable state identity, exact tool identities, and
   launcher hardening.
2. Add immutable plan bundles and a dedicated action with its exact effect.
3. Add local operator enrollment, signed approval, and fresh apply
   authentication.
4. Add the target lease, managed release adapter, recovery, and independent host
   proof.

The pure contracts and planners remain extraction candidates for Cafetera.
GameCarry keeps concrete versions, artifacts, Git policy, approvals, and host
bindings.

The first native effect cannot start until these choices are complete:

- The initial supported host tuples.
- The exact Git authority policy for each host.
- The artifact catalog for pnpm, Lix, Haxe, and Beads.
- The same-user threat boundary and local key reset policy.
- The exact read-only Beads preflight contract.

The recommended initial scope is macOS arm64 and Linux x64. Other tuples must
fail closed until their artifacts and real-host evidence exist.

The recommended local threat boundary excludes root and malicious code that
already runs as the same user. The design still rejects ambient actor strings,
copied approvals, unattended use without the passphrase, and other local users.

The recommended Beads preflight is read-only. Database creation and migration
need a different workspace effect and recovery contract.

## Verification and unresolved gaps

This reconciliation used direct source inspection only. It did not run the tests
that the Oracle proposed.

Each implementation slice needs focused negative controls. The final task also
needs real macOS and Linux proof before it can close.

The following controls are mandatory for the first slice:

- Node, Git, or Beads prerequisite failure produces `Blocked`.
- A blocked plan cannot create an action or consume an approval.
- A stable state digest stays equal across timestamp-only changes.
- `NODE_OPTIONS` and `NODE_PATH` preload canaries do not reach Cafops.
- Version 1 tool identity artifacts remain readable but cannot authorize apply.

The local processor is `gpt-5.6-sol` at `xhigh`. This document records the local
disposition before implementation starts.
