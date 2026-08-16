# Operation progress and terminal evidence

GameCarry now uses one typed event format for long-running work. The first real
producer is independent bundle verification.

This format gives the CLI, Electron, and mobile applications the same meaning
for progress. A host adapter does not invent its own success state.

## Why this exists

A native reader can report that it processed another block of bytes. That fact
does not prove that a bundle is valid or that a receipt reached storage.

Before this contract, no shared rule controlled how applications interpreted
native progress. The design permitted completion after the read alone. It also
permitted completion only after receipt publication.

The shared contract keeps these facts separate:

```text
native byte facts
  -> Haxe operation events
  -> canonical terminal operation receipt
  -> linked bundle-verification receipt
```

The terminal operation receipt records that one operation reached a terminal
state. The linked bundle-verification receipt owns the separate bundle result.

For example, a completed operation can link an `invalid` verification receipt.
This means that the verifier finished and found mismatched bundle bytes.

## The event format

Each `OperationEvent` contains these portable fields:

- one format version and operation identifier.
- one positive sequence number.
- one closed phase, such as `hashing` or `terminal`.
- an optional logical item identifier.
- canonical decimal byte counts.
- terminal status and receipt identity on the final event only.

The first event has sequence `1` and phase `started`. Every later event uses the
next sequence number. No event can follow the terminal event.

A later minor version can add fields that an older consumer ignores. A new field
must not change the meaning of an existing field. Such a change requires a new
major version.

Byte counts use decimal text because JavaScript cannot exactly represent every
unsigned 64-bit integer. The codec rejects leading zeroes and overflow. The
timeline validator rejects regression and totals that change during an
operation.

The native reader never sends an archive path to an application. Haxe keeps
`bundle-archive` or creates a stable identifier such as `entry-3a…` from the
path. This rule prevents a personal path from entering a progress log.

## Progress sampling

The Node reader reports byte deltas for each bounded read. Haxe adds these
deltas and owns the public sequence.

Haxe publishes the first progress event. It then publishes one event after each
8 MiB of additional work. It publishes a final progress sample when space
remains. The terminal event always contains the exact final byte count.

An operation timeline accepts at most 100,000 events. Haxe reserves the final
event slot. If progress reaches this limit, Haxe stops optional progress events
and continues the verification.

This sampling affects display frequency only. It does not change the bytes that
the verifier reads or the final byte count.

## Terminal states

The contract has these terminal states:

- `completed` means that the operation finished its defined work.
- `cancelled` means that cancellation stopped the work.
- `failed` means that the operation ended with a typed problem.
- `handoffStarted` means that another application received a handoff request.
- `userConfirmationRequired` means that GameCarry needs a separate user claim.

`handoffStarted` does not mean that another application imported or restored a
bundle. Mobile code keeps these claims separate.

The terminal event names one canonical `OperationTerminalReceipt`. This receipt
binds the operation ID, times, final sequence, status, byte counts, issues, and
optional domain receipt.

The operation receipt is returned as canonical in-memory evidence in this slice.
GameCarry does not publish it to a separate durable journal yet. The linked
bundle-verification receipt already has its own durable sidecar.

## Ownership by layer

The shared contracts package owns the wire records and strict codecs. The engine
owns sequence numbers, byte totals, sampling, redaction, and terminal receipt
construction.

The Node adapter reports byte facts only. It cannot assign a sequence number or
claim success.

The current application adapters have narrow roles:

- The CLI validates one supplied event and prints canonical JSON or a human
  line.
- The Electron adapter adds a renderer request ID without changing event
  meaning.
- The mobile reducer creates display state and rejects stale or skipped events.

The Electron adapter runs bundle verification in a fresh utility process. It
adds a renderer request ID, but it does not change event meaning. The main
process validates the complete event sequence and terminal receipt before it
returns a terminal result.

The mobile application does not run a local verifier yet. Its reducer defines
the safe display boundary for that later connection.

## Failure behavior

The engine stops if the trusted clock or event publisher rejects required
evidence. It also stops if a native progress fact is malformed or overflows the
unsigned 64-bit byte range.

An incomplete stream has no terminal receipt. Applications must not infer a
terminal result from the last progress event.

The timeline and summary are frozen method tables with detached return values.
TypeScript uses structural types, so another object can imitate their shape.
Only canonical receipt bytes and a trusted owner provide evidence authority.

## Focused validation

Use the repository-pinned Node and pnpm versions:

```sh
pnpm --filter @gamecarry/contracts-hx test
pnpm --filter @gamecarry/engine-hx test
pnpm --filter @gamecarry/platform-node test
pnpm --filter @gamecarry/cli test
pnpm --filter @gamecarry/desktop test:contracts
pnpm --filter @gamecarry/mobile test
```

The fixtures cover strict decoding, timeline order, byte sampling, cancellation,
path redaction, receipt links, caller mutation, and TypeScript read-only output.
