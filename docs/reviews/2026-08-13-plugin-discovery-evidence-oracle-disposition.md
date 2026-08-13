# Plugin discovery evidence: Oracle disposition

## Outcome

Accepted with a bounded implementation order.

The native helper will report filesystem facts. Haxe will validate those facts
and commit one typed observation. A separate pure Haxe projector will convert
the admitted observation into GameCarry artifact candidates.

The private transport can stream entries from the helper, but transport is not
the product architecture. The helper must not decide artifact grouping. Node
must not construct a successful inventory object. A digest without the exact
canonical evidence bytes is not an inventory.

All platform support reports stay `Unsupported` until the contracts, required
haxe.rust primitives, and real Darwin/APFS conformance tests are complete.

## Why this review was requested

The current planner produces an approved request for host work. It does not
observe the host. The current native protocol can return one digest, but it
cannot return the typed directory and file facts that are required to identify
backup candidates.

That left an important design question: which layer can truthfully say that a
file was observed, and which layer decides that observed files form one backup
artifact?

The review used GameCarry commit
`afb5bbf1a16e4b9dfa88d3d1e69d9ae4ba85e395`. The Oracle request was
`orq_20260813T084917Z_6da99ab1`. caf-oracle confirmed the selected and observed
model as GPT-5.6 Pro. The captured response digest was
`85d54aa681dac51b0a172b484f5e81ce7cd65cb1aefc5b17ae49e596b0b0c37c`.

## Accepted authority model

Discovery uses three different values because they make different claims:

1. A **discovery definition** freezes the selected installation and the
   manifest fields that affect candidate grouping.
2. A **tree observation** records checkpoint-stable directory and regular-file
   facts for one approved enumeration effect.
3. An **artifact candidate set** is a deterministic Haxe projection from the
   frozen definition and admitted observations.

The flow is:

```text
strict manifest snapshot
  -> discovery definition + authority plan
  -> exact approval and bound execution
  -> native helper streams provisional facts
  -> Haxe validates and atomically commits one observation
  -> pure Haxe projects artifact candidates
  -> later backup planning requires fresh admission
```

No value silently upgrades itself into the next claim. In particular:

- An authority plan says what host work may run. It is not host evidence.
- A native commit says that the helper completed one transcript. It is not the
  public observation digest.
- A persisted observation is audit evidence. It cannot authorize a later
  backup by itself.
- A candidate ID selects a candidate inside one admitted set. It is not a file
  capability.
- Exact file reads alone do not prove that directory membership stayed the
  same. Later backup success also needs a final membership check.

## Accepted ownership

- `contracts-hx` owns closed, versioned discovery-definition, observation,
  candidate, evidence-reference, and receipt schemas and codecs.
- `engine-hx` owns strict manifest snapshots, deterministic planning, stream
  admission, freshness, candidate projection, and truthful outcomes.
- The Haxe-authored native helper owns root-bound native observation and the
  checks needed for a checkpoint-stable result.
- The Node/Electron adapter owns fixed process launch, byte transport,
  backpressure, private descriptor transfer, clocks, and provisional storage.
  It cannot create a typed observation success.
- Receipts refer to typed evidence digests. They do not contain inventories,
  native paths, or private storage locators.

The helper remains product-neutral. Plugin IDs, installation IDs, grouping,
artifact kind, and GameCarry policy do not enter its protocol.

## Immediate correction found during reconciliation

The live manifest and authority-plan codecs disagree about exclusions.

`PluginManifestCodec` permits an exclusion to start with `*` or final `**`,
while still requiring includes to start with a literal directory. The
authority-plan codec applies its literal-root rule to both arrays. Therefore, a
strictly valid manifest can fail only after planning.

This mismatch must be corrected before matcher semantics, request digests, or
cross-language fixtures become stable. Includes remain literal-rooted.
Exclusions retain their documented ability to start with a wildcard. Both
codecs must use the same closed matcher grammar.

## First implementation slice

The next slice will stay pure and will not give the helper filesystem power.
It will:

1. make include and exclude grammar consistent;
2. add `gamecarry.discovery-definition@1` and a strict canonical codec;
3. bind the selected installation, rule-to-effect mapping, grouping,
   portability, sensitivity, transforms, and all required effect IDs;
4. return the frozen definition and the existing authority plan together;
5. keep `BackupPlanV2` focused on authority instead of adding product grouping
   fields to it.

The definition digest is derived identity. The manifest remains authored
authority. The frozen definition becomes the exact projection input for that
run.

The slice must prove deterministic bytes and digests, immutable snapshots,
strict rejection, TypeScript/classic parity, and cold/warm compiler-server
isolation.

## Accepted later sequence

After the first slice:

1. Add a canonical streaming tree-observation format and closed path policy.
2. Add engine admission, a non-serializable freshness lease, typed receipt
   references, and pure candidate projection.
3. Add CSTR protocol major 2 with `Begin`, zero or more `Entry` records, and one
   `Commit`. Protocol major 1 is not reinterpreted.
4. Add the fixed Node/Electron byte transport and provisional evidence spool.
5. Merge and pin the required haxe.rust support-crate and descriptor-relative
   native facilities before the helper receives authority.
6. Implement the Darwin/APFS helper while support remains disabled.
7. Run the real operating-system adversarial matrix.
8. Use a final isolated change to enable only the exact proven profile.

Backup materialization, archive creation, upload, publication, verification,
and restore remain separate work.

## Constraints accepted now

- The production evidence path is streaming and has a hard byte limit.
- Only directories and regular files enter the public observation.
- Native paths, descriptors, object IDs, ownership, permissions, timestamps,
  raw errors, and evidence-store locators stay out of portable values.
- Entry order uses exact unsigned UTF-8 segment bytes, not locale or host
  collation.
- Exact bytes remain path identity. A pinned Unicode policy is used only to
  reject normalization and case-fold collisions.
- Any truncation, mutation, cancellation, helper crash, limit failure,
  transport failure, or invalid commit produces no inventory.
- A decoded or structurally forged JavaScript object cannot recreate live
  admission.
- Persisted evidence is audit-only in version 1. Later backup planning requires
  a live, one-use freshness lease from the same execution.
- Whole-attempt failure is required. There are no partial or best-effort
  inventories.

## Decisions intentionally deferred

The review recommends exact matcher and grouping rules, a pinned Unicode
case-fold table, freshness duration, and runtime limits. Those choices need
focused fixtures or native measurements before they become contracts. They are
not accepted merely because the Oracle proposed concrete values.

Linux and Windows profiles, persistent evidence re-admission, APFS snapshot
authority, links and mount traversal, process evidence, actual backup byte
capture, and reusable framework extraction also remain deferred.

Electron main is trusted composition and transport in this design. Treating it
as adversarial would require a separate attestation architecture.

## Stop conditions

Keep every profile unsupported if any implementation needs one of these:

- Node constructs a successful typed observation.
- The helper decides GameCarry artifact grouping.
- A native path or object identity enters a portable contract.
- A digest is accepted without the matching canonical bytes.
- A partial stream becomes durable evidence.
- Host string case conversion decides collision behavior.
- Persisted bytes recreate live admission.
- A weaker path or syscall fallback is required.
- Required haxe.rust primitives or mandatory real-OS fixtures remain absent.

## Final disposition

The Oracle response is accepted as architecture input, not as proof of an
implementation. The live-code check confirmed its main authority analysis and
its include/exclude grammar finding. The proposed exact schemas remain design
input until each bounded slice lands with strict codecs, negative controls,
cross-target evidence, and independent review.
