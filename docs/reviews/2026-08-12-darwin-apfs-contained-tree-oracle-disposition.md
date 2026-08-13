# Oracle disposition: Darwin APFS contained-tree design

- **Review date:** 2026-08-12
- **Target:** Bead `gc-d5s.2.3`
- **Reviewed GameCarry commit:** `bca94bd`
- **Oracle request:** `orq_20260812T211947Z_a21bbf45`
- **Oracle model evidence:** selected and observed GPT-5.6 Pro
- **Local processor:** `gpt-5.6-sol` at `xhigh`
- **Disposition:** accept the object-capability design with local qualifications

## Outcome

GameCarry will give one helper process access to one approved directory object.
The Node host will pass that open directory to child file descriptor 3. The
helper will adopt it once and will not expose its number or native path.

Every later open will use one name relative to an approved directory handle. The
helper will validate the opened object before it reads entries or bytes. It will
discard the complete result if a relevant fact changes.

This design provides a checkpoint-stable observation of exact opened objects. It
does not provide an atomic filesystem snapshot. It also does not prove that an
object kept its original pathname during use.

The Darwin profile remains unsupported until the complete real-host corpus
passes. This review does not authorize the final support switch.

## Small mental model

The trusted application opens a directory after the user approves it. That open
directory is the authority. Its pathname is not the authority.

```text
approved directory object
  -> fixed child descriptor 3
  -> private owned Rust directory handle
  -> one-component relative opens
  -> validate each opened object
  -> read only validated entries and bytes
  -> validate again
  -> publish one digest, or publish no evidence
```

An object capability is an open operating-system object that carries authority.
Renaming the object does not retarget its open descriptor to another object.

Checkpoint-stable means that required facts match at defined checks. It does not
mean that no change occurred between two checks.

## Local baseline

The current source has a safe but powerless helper seam:

- The Haxe helper generates safe Rust through haxe.rust Metal.
- The generated crate forbids unsafe Rust.
- The helper accepts no root, path, argument, or environment value.
- The helper performs no filesystem operation.
- The Node host exposes only write, close-input, and terminate operations.
- No product factory can bind the new `FilesystemReadSession` facade.
- Every current platform report remains unsupported.

The exact local host reports:

```text
Darwin 24.4.0
macOS 15.4
build 24E248
arm64
```

The installed macOS SDK defines these required primitives:

- `O_NOFOLLOW_ANY` and `O_RESOLVE_BENEATH`
- `AT_SYMLINK_NOFOLLOW_ANY` and `AT_REALDEV`
- `FSOPT_NOFOLLOW_ANY` and `FSOPT_RETURN_REALDEV`
- real device and filesystem identifiers
- generation counts and extended object flags
- snapshot, removable, and automount flags
- `SF_DATALESS` and synthetic-object flags
- Disk Arbitration internal, removable, and ejectable facts.

The pinned `rustix` 1.1.4 source does not expose the macOS versions of
`O_NOFOLLOW_ANY` or `O_RESOLVE_BENEATH`. It exposes `O_RESOLVE_BENEATH` only for
FreeBSD. A Darwin-specific native facade must own this gap.

No local command in this reconciliation transferred a descriptor or read a game
tree. No APFS race or attack test ran.

## Oracle claim matrix

### Retained

#### Use one fixed child descriptor

The Node host will map one consumed root grant to child file descriptor 3. The
helper will adopt the descriptor once and duplicate it as close-on-exec. It will
then close the original descriptor slot.

This is smaller than an `SCM_RIGHTS` socket exchange for one launch-time root.
The public API will still describe an opaque root grant, not a Unix descriptor.
That distinction keeps a future Windows handle implementation possible.

#### Use runtime-enforced one-shot grants

A TypeScript brand alone does not stop code from creating a similar object. The
Node module must keep grant state in a private runtime registry. It must reject
unknown and previously consumed objects before process creation.

The grant creator stays in trusted composition code. Plugins and renderers never
receive the grant.

#### Use object identity, not pathname prefixes

The helper will use descriptor-relative operations for all descendants. It will
not use joined paths, absolute paths, `realpath`, `cwd`, or `fchdir`.

Each input name is one validated component. Each child is opened relative to an
already authorized directory descriptor.

#### Keep the mount claim narrow

Darwin has no public atomic open flag that also forbids mount crossing. An open
can therefore return a descriptor from a nested foreign mount.

The helper must compare logical and real mount identities immediately. It must
close a foreign descriptor before `readdir` or `pread`.

The accepted claim is:

> A foreign-mount descriptor can exist briefly, but no entry or byte is read
> through it and no evidence includes it.

The profile remains unsupported if the product later requires zero foreign
descriptor acquisition.

#### Validate exact stored names

The logical request uses NFC Unicode and exact case. The native helper must
compare the exact stored UTF-8 name around each open.

The helper must not normalize or case-fold a native name into acceptance. This
rule prevents case-insensitive APFS from accepting another stored name.

#### Reject unsupported native object states

Version 1 will reject:

- symbolic links and detected firmlink redirections
- foreign logical or real mount identities
- dataless and synthetic objects
- special files
- objects with unavailable or zero required generation counts
- selected regular files whose link count is not one
- roots whose physical-device status is not clearly internal
- filesystem facts outside the exact tested APFS capability vector.

There is no weaker fallback after a missing primitive or ambiguous fact.

#### Use two directory snapshots

The helper will enumerate each directory twice. It will sort exact UTF-8 name
bytes before it processes the first snapshot.

The second snapshot and directory metadata must match the first snapshot. If
they differ, the operation returns uncertainty and no evidence.

Only `EINTR` can retry the same syscall on the same object and offset. The
operation never restarts against a changed namespace.

#### Keep hard-link and snapshot wording exact

Each selected regular file must have one link at every required checkpoint. The
helper also compares its file ID, link ID, parent ID, timestamps, and generation
count.

This proves checkpoint uniqueness only. It does not prove continuous uniqueness
between checks.

The complete tree result is checkpoint-stable. It is not an atomic snapshot of
the directory tree.

#### Keep evidence portable

Native object IDs prove which opened object supplied the bytes. They do not
enter the public digest.

The digest will bind the profile, exact request, logical paths, entry types,
logical sizes, file content digests, and selected directory structure. The final
encoding needs Haxe-owned golden vectors before implementation closes.

An expected content-digest mismatch needs its own closed failure outcome. It
must not appear as a native I/O failure or observed evidence.

#### Keep close and cancellation claims separate

`close()` immediately revokes GameCarry's ability to request or accept work. It
does not claim that the kernel has already reaped the child process.

Node records process and stream termination later from the `close` event. Every
frame after application revocation is ignored for evidence settlement.

#### Keep unsafe code outside generated GameCarry Rust

Raw descriptor adoption, Darwin attribute buffers, directory streams, Core
Foundation, and Disk Arbitration require a small audited native boundary.

The generated GameCarry crate stays under `#![forbid(unsafe_code)]`. The unsafe
implementation belongs behind a safe, typed haxe.rust facade.

### Retained with qualifications

#### A separate native support crate is the preferred boundary

The Oracle proposes a new haxe.rust mechanism that copies a local support crate
and adds it as a deterministic Cargo dependency.

The ownership decision is retained. The exact compiler feature is not yet
accepted.

The haxe.rust work must first prove that its current typed extern,
`@:rustCargo`, and `@:rustExtraSrc` facilities cannot preserve
`forbid(unsafe_code)` with the required package boundary.

If they cannot, haxe.rust can add one closed repository-owned support-crate
registration feature. Application code must not register arbitrary paths or
arbitrary crates.

#### Use `rustix` only where it exposes the exact operation

`rustix` is suitable for common owned-descriptor operations. It is not the
containment policy.

The current crate does not expose both required Darwin strict-open flags. The
Darwin support facade must use the pinned libc boundary for those calls. It must
not construct weaker operations through a portable fallback.

#### Treat the Oracle hash layout as a draft contract

The proposed domain-separated encodings are a sound starting point. GameCarry
owns the final wire and evidence meanings.

The implementation must add independently authored Haxe vectors first. Both
generated Rust and portable Haxe must produce the exact same bytes.

#### Audit inherited descriptors with a bounded method

The helper must reject unexpected inherited descriptors. The exact scan method
and maximum file-descriptor limit remain design details.

The real process test must prove that unrelated parent descriptors do not arrive
in the child. A high process limit must fail closed or use another reviewed
complete enumeration method.

#### Derive supported limits from memory use

The wire decoder can retain a larger absolute ceiling. The native supported
profile needs a smaller runtime ceiling.

The implementation must derive this value from the worst-case snapshot record
and an explicit memory budget. It must fail before partial evidence appears.

### Deferred

- Linux `openat2` and Windows `NtCreateFile` profiles remain separate work.
- A reusable `cap-std` abstraction remains deferred.
- APFS snapshot authority remains a possible stronger future profile.
- A second physical proving host is useful but does not block version 1.
- Signed and notarized distribution remains separate release work.
- A typed file inventory remains separate from the first digest-only result.

### Rejected

- Do not send a native root path through CSTR.
- Do not give plugins or renderers a root path, descriptor, or grant.
- Do not use `SCM_RIGHTS` for the one-shot version 1 launch.
- Do not use a generic daemon or one helper process per effect.
- Do not use `cap-std` as evidence for APFS-specific containment.
- Do not put raw libc or unsafe Rust in GameCarry source.
- Do not expose raw descriptor numbers, arbitrary flags, or native errors.
- Do not use `Dynamic`, `Any`, reflection, or unchecked casts for this seam.
- Do not claim continuous namespace membership or atomic snapshot behavior.

## Owner decisions

This disposition accepts these choices for the first candidate profile:

1. A foreign-mount descriptor can open briefly, but it must close before use.
2. An authorized descriptor keeps authority to its exact object after rename.
3. Any detected rename or relevant mutation suppresses the complete evidence.
4. Hard-link uniqueness is a checkpoint claim.
5. Tree evidence is checkpoint-stable, not atomic.
6. The initial allowlist contains only Darwin 24.4.0 build 24E248.
7. The initial allowlist contains only the exact tested APFS case mode.
8. Disk Arbitration supplies required internal-device evidence.
9. The helper starts from an already approved object.
10. Trusted composition owns any historical path and root-firmlink rule.
11. Synchronous `close()` means immediate application revocation.
12. Process reaping is a separate later fact.
13. Public hashes exclude native object and device identities.
14. Version 1 rejects dataless objects instead of materializing them.
15. Expected digest mismatch receives a distinct closed outcome.

These choices are intentionally conservative. They define what version 1 can
claim and what it cannot claim.

## Integrated work plan

### Phase A: finish the disabled GameCarry seam

1. Add the Haxe `FilesystemReadSession` facade.
2. Map protocol outcomes without exposing paths or native diagnostics.
3. Add crash, cancellation, redaction, and settlement tests.
4. Keep every platform unsupported.

This phase does not need a native root. It can continue while the haxe.rust
boundary is reviewed.

### Phase B: add product-neutral haxe.rust resource facades

Use dedicated haxe.rust worktrees, Beads, and pull requests.

1. Prove the smallest safe support-crate packaging seam.
2. Add one-shot inherited-descriptor ownership without a raw integer getter.
3. Add strict, one-component read-only descriptor operations for Darwin.
4. Add closed typed observations for the required Darwin facts.
5. Add an incremental SHA-256 facade with known-answer vectors.

Every public type must describe resource ownership and destruction. Each native
unsafe block needs a stated invariant and a focused runtime test.

### Phase C: pin the merged haxe.rust work

1. Merge each reviewed haxe.rust pull request.
2. Update GameCarry to the exact merge commit.
3. Redownload the dependency from a clean source binding.
4. Regenerate the helper and inspect the generated Rust.
5. Keep the Darwin profile unsupported.

GameCarry must not pin an unmerged haxe.rust branch.

### Phase D: transfer and validate the root

1. Add the private runtime-branded root grant.
2. Consume it once in the fixed Node launcher.
3. Map it to child descriptor 3.
4. Close the parent descriptor before root binding completes.
5. Adopt and audit descriptors in the child.
6. Validate the exact OS, build, APFS, mount, device, and root facts.

The helper still returns no filesystem evidence in this phase.

### Phase E: implement exact reads and tree hashing

1. Add one-component child authorization.
2. Add bounded `pread` hashing with pre-validation and post-validation.
3. Add exact expected-digest mismatch behavior.
4. Add two-snapshot deterministic enumeration.
5. Add frozen Haxe and Rust hash vectors.
6. Add closed limit and uncertainty outcomes.

### Phase F: prove the real profile

Run unit, process, APFS, privileged mount, external-device, disk-image,
firmlink, hard-link, mutation, case, Unicode, sparse, dataless, cancellation,
crash, descriptor-leak, and canary tests.

Test hooks must exist only in test builds. The release helper must contain no
race barriers or raw native diagnostics.

The support switch remains blocked if a mandatory real fixture is unavailable.
It also remains blocked if an unauthorized object contributes entries or bytes.

### Phase G: independent review and isolated support switch

1. Review the exact implementation and exact evidence independently.
2. Reproduce locked builds and the mandatory attack results.
3. Resolve every missing or uncertain test result.
4. Change only the exact build and capability allowlist in the final commit.

The final support-switch diff must not change syscalls, protocol data, hashes,
limits, or lifecycle behavior.

## Verification in this reconciliation

The local review read the complete 2,676-line Oracle response. The Oracle ledger
reports a complete response and valid GPT-5.6 Pro proof.

The following read-only checks ran on the current host:

```text
uname -a
sw_vers
xcrun --show-sdk-path
SDK header searches for strict-open, APFS, mount, and Disk Arbitration facts
macOS man-page searches for open and getattrlist contracts
pinned rustix 1.1.4 source inspection
haxe.rust native-facade and extra-source mechanism inspection
```

These checks support the architecture plan. They do not prove runtime
containment.

## Unresolved proof gaps

- No root descriptor has entered the helper.
- No inherited-descriptor audit has run.
- No Darwin descriptor-relative filesystem operation has run.
- No APFS race, firmlink, mount, hard-link, or dataless test has run.
- No local check exercised an outside canary.
- The final hash encoding and supported memory limits are not frozen.
- The haxe.rust support-crate seam does not exist yet.
- The GameCarry `FilesystemReadSession` facade has no product binding path yet.
- No platform support report has changed.

These gaps are implementation work. They are not reasons to weaken the accepted
safety contract.
