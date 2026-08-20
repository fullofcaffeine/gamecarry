# Process observations and `processAbsent`

## Why this contract exists

A plugin can require a reviewed application to be absent during discovery. The
manifest calls this condition `processAbsent`.

The manifest does not supply a process name, PID, executable path, or command.
It supplies one ID from GameCarry's reviewed process catalog.

Planning creates two related records:

- an `observeProcess` effect identifies the allowed read-only host check; and
- the discovery definition records the expected `absent` state and affected
  artifact rules.

Neither record says what is running on the host.

## Portable audit record

`gamecarry.process-observation@1` records one closed result for one exact
observation effect.

```json
{
  "formatVersion": "gamecarry.process-observation@1",
  "plugin": {
    "id": "example.synthetic-game",
    "version": "0.1.0"
  },
  "platform": "windows",
  "definitionDigest": "sha256:...",
  "authorityPlanDigest": "sha256:...",
  "executionId": "execution-1",
  "requirementId": "observe:synthetic-game",
  "effectId": "observe:synthetic-game",
  "identity": "synthetic-game",
  "state": "absent"
}
```

The only states are `absent` and `present`.

An adapter must report uncertain, failed, unsupported, or cancelled work as a
receipt outcome. It must not create a process observation for those outcomes.

The record contains no PID, executable name, command line, native path,
timestamp, raw host result, or process list.

## Exact binding

Call `ProcessObservationCodec.decodeForPlannedExecution` with the complete
planned discovery and expected execution ID.

The decoder revalidates the plan and definition. It then checks all of these
relationships:

- plugin version and platform;
- definition and authority-plan digests;
- execution, requirement, and effect IDs;
- the `observeProcess` effect kind; and
- the reviewed process-catalog identity.

Unknown fields and values fail closed. The returned digest identifies the
canonical JSON bytes. It grants no host access.

## Live admission

A decoded record is durable audit data. It is not fresh execution authority.

`BoundExecution.admitProcessObservation` requires the exact receipt object
created by the same open execution. The receipt must have an `observed`
disposition, no cancellation, and the same evidence digest.

Successful admission returns an `AdmittedProcessObservation`. This object is a
one-use, request-local lease. Serialized fields cannot recreate the lease.

Close or cancellation revokes admission. Replays, foreign receipts, changed
bytes, duplicate admissions, and failed outcomes are rejected.

## Candidate projection

Candidate projection requires one admitted tree observation for each discovery
rule. It also requires one admitted process observation for each frozen process
precondition.

When the reviewed process is absent, projection can continue. The durable
candidate set cites the exact process-observation digest and catalog identity.

When the process is present, projection returns `PreconditionNotSatisfied`. This
is a valid observed product outcome, not an evidence parser error. The outcome
names the affected discovery rules.

Both successful and blocked outcomes consume the live leases. A caller cannot
reuse old process evidence for another projection.

The pure candidate codec also requires the canonical process records. It rejects
missing, changed, duplicate, or `present` evidence. This lets an offline
reviewer reproduce the candidate set's complete evidence relationship.

## What this does not prove

The observation proves the state returned for one reviewed check in one
execution. It does not prove that the process stayed absent afterward.

It does not authorize file reads, backup capture, archive creation, restore, or
publication. A later backup operation needs a new plan-bound process check and
its own approved effects.

Version 1 has no time-duration freshness claim. Its freshness is the exact open
execution and one-use lease. A future duration policy needs a reviewed clock
contract and focused fixtures.

No current platform implements the real process catalog or native detector.
Every platform remains `Unsupported` until an operating-system fixture proves
the exact identity rules.

## Validation

The focused engine suite checks strict TypeScript and classic JavaScript. It
also checks cold and warm compiler-server output.

Adversarial cases cover forbidden host fields, wrong scope, present processes,
missing evidence, changed digests, foreign receipts, replay, cancellation, and
closed executions.

Run:

```sh
pnpm --filter @gamecarry/engine-hx test
```
