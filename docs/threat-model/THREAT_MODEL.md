# GameCarry threat model

- **Status:** Accepted security baseline; controls are implemented through
  linked Beads rather than assumed complete
- **Date:** 2026-07-31
- **Scope:** local bundle/plugin workflows, desktop/mobile shells, storage and
  cloud adapters, credentials, generated plugins, and operation reporting

GameCarry reads data users care about and later writes into game installations.
A false success can be as harmful as an obvious crash: the user may delete the
only good source after being told a backup is safe. Security therefore includes
integrity, containment, recoverability, credential privacy, and honest status.

## Assets to protect

- original game saves, projects, configurations, screenshots, and add-ons;
- destination installations and unrelated files near them;
- completed `.gpb` bundles and their integrity/provenance metadata;
- rollback snapshots, journals, partial uploads, and resumable state;
- OAuth refresh/access tokens and OS credential handles;
- user identity and private path/file-name metadata;
- plugin trust decisions and capability grants;
- operation history and receipts; and
- the user's confidence about whether backup, verification, publication,
  restore, rollback, or mobile import actually completed.

## Trust boundaries

```text
untrusted archives / manifests / plugins / cloud bytes
                         |
                         v
parsers + structural/security validators (no effects)
                         |
                         v
typed plans + policy approval + user decisions
                         |
                         v
host-issued scoped capability handles
                         |
                         v
Node/Electron/Expo/native/provider adapters (effects)
                         |
                         v
staging + independent verification + atomic publication + receipts
```

Additional boundaries:

- Electron renderer → preload → main → utility process;
- Expo JavaScript → supported Expo modules → optional narrow native module;
- local application → OS credential store;
- local application → OAuth/provider APIs;
- LLM/user-authored candidate → validated manifest → separately assigned trust;
- raw source payload → derived portable projection; and
- generated TypeScript → JavaScript/runtime behavior.

Crossing a boundary requires an explicit typed contract. Data does not become
authority because it parsed, type-checked, came from a signed catalog, or was
suggested by a trusted model.

## Threat actors and failure sources

- a deliberately malicious `.gpb` or `.gcp` author;
- a compromised or mistaken plugin/catalog author;
- an LLM generating broad or privacy-invasive rules;
- a compromised Electron renderer or web content;
- a malicious/tampered cloud object or provider response;
- another process changing source/target data during an operation;
- crashes, cancellation, power loss, disk-full, permission changes, and network
  interruption;
- filesystem differences in case folding, Unicode normalization, links, device
  nodes, and atomicity;
- accidental developer errors that turn uncertainty into success; and
- compromised dependencies or leaked repository/CI credentials.

The model does not assume the local OS/kernel is hostile after full compromise.
It does assume every external file and downloaded plugin is untrusted.

## Threat and control matrix

The “required evidence” column names the proof expected before the related Bead
can close. A listed control is a requirement, not a claim that current bootstrap
code already implements it.

| Threat                                 | Failure example                                                                     | Required controls                                                                                                                                                                     | Required evidence / owner                                                                       |
| -------------------------------------- | ----------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------- |
| Archive path traversal                 | `../../Documents/file`, `/etc/passwd`, drive or UNC path escapes extraction root    | Decode and normalize before write; reject absolute, parent, NUL, ambiguous separators; join under a host-granted staging root; verify final destination containment                   | Malicious archive corpus across supported platforms; `GC-BND.*`                                 |
| Symlink/hardlink/special-file escape   | archive entry points outside staging or overwrites a device/socket                  | Reject links and special files by default; do not follow links during enumeration/extraction; re-check destination at effect time                                                     | Symlink, hardlink, junction/reparse, FIFO/device fixtures; `GC-BND.*`, `GC-PLG.2`               |
| Decompression bomb/resource exhaustion | tiny archive expands to disk/memory exhaustion or millions of entries               | Preflight entry count, individual/total uncompressed sizes, compression ratios and integer overflow; stream with byte/time/cancellation limits; reserve capacity                      | Boundary/overflow/ratio fixtures and memory/disk measurements; `GC-BND.*`, mobile archive spike |
| Duplicate/ambiguous archive names      | two names normalize to the same target on Windows/macOS                             | Reject duplicate raw names, normalized names, case-fold and Unicode-normalization collisions before extraction                                                                        | Cross-platform collision corpus; `GC-BND.*`                                                     |
| Tampered/undeclared payload            | manifest hash differs, payload missing, extra executable entry appears              | Canonical manifest; declared entry set; stream size/SHA-256 of every payload; reject missing/extra/duplicate/ambiguous entries; never execute contents                                | Independent verifier and corrupt-entry mutations; `GC-BND.*`                                    |
| Source race/torn backup                | game writes a world while it is read                                                | Quiescence policy; pre/post metadata; open/read identity checks where available; fail/retry changed artifacts; never call a torn snapshot verified                                    | Mutation-during-read fixtures and real game quiescence evidence; engine/game plugin Beads       |
| Target race/TOCTOU                     | path or link changes between validation and commit                                  | Resolve effects through scoped handles; stage privately; avoid check-then-open by path where host supports handle-relative APIs; revalidate immediately before commit                 | Race harness and platform-adapter conformance; `GC-PLG.2`, restore Beads                        |
| Partial bundle write                   | crash leaves a file that looks complete                                             | Write `.partial`; close; independently verify; atomically rename/provider-commit; final name only after terminal publication                                                          | crash/disk-full/cancel at every phase; bundle/storage Beads                                     |
| Partial restore                        | crash after deleting/replacing some target items                                    | Preflight; stage all outputs; rollback snapshot/journal before mutation; atomic replace where possible; journaled commit otherwise; post-commit verify; automatic rollback on failure | fault injection at every commit step plus rollback verification; restore Beads                  |
| Partial cloud upload                   | provider contains truncated object presented as backup                              | Resumable sessions, explicit provider commit, final size/digest check, distinct local verification and publication states                                                             | network interruption/resume fixtures; storage/cloud Beads                                       |
| Credential disclosure                  | token appears in bundle, log, receipt, catalog, source, crash or LLM prompt         | PKCE and least scopes; OS-backed secure storage; opaque credential handles; centralized redaction; no secret serialization; secret scans                                              | token canaries through logs/receipts/bundles/prompts, CI secret scanning; cloud/QA Beads        |
| Malicious plugin authority             | plugin requests shell, absolute paths, ambient filesystem/network or code execution | Declarative closed schema; unknown field/capability rejection; host capability handles; independent plan validation; no downloaded JS/native code; trust separate from parsing        | accepted/malicious manifests and capability-bypass fixtures; `GC-PLG.1`, `GC-PLG.2`             |
| LLM overcollection                     | generated `**/*` rule captures credentials or unrelated home data                   | GeneratedCandidate trust; literal-rooted includes; default secret exclusions/sensitivity review; redacted probes; dry-run inventory; explicit human promotion                         | malicious/broad prompt outputs and privacy review fixtures; plugin/QA Beads                     |
| Renderer compromise                    | injected UI calls Node filesystem, tokens or utility process directly               | sandbox, context isolation, no Node integration, narrow immutable preload RPC, validated messages, utility-process effects, no payload bytes over renderer IPC                        | Electron config regression and RPC authorization tests; `GC-DESK.*`                             |
| Native bridge overreach                | Expo module exposes arbitrary path/native invocation                                | supported Expo APIs first; measured ADR for smallest native capability; opaque handles; allowlisted operations; Swift/Kotlin conformance tests                                        | capability-spike evidence and native negative tests; `GC-MOB.*`                                 |
| Wrong target/version restore           | verified payload is written to an incompatible game/edition/version                 | plugin/version compatibility, installation evidence, explicit plan and target selection, preconditions, conflict policy, post-restore rescan                                          | incompatible-target fixtures and real-device/game tests; game/restore Beads                     |
| Account/entitlement bypass             | copying local protected files is presented as portable purchase                     | portability/sensitivity classification; account-managed reference/instructions; no token/entitlement copying; default whole-game mode Forbidden                                       | protected/account-managed fixtures and policy review; game plugin/QA Beads                      |
| False backup success                   | archive closed but not verified/published; UI says “backed up”                      | separate creation, verification and publication receipts; success only after independent verify and final commit; item-level limitations remain visible                               | state-machine tests for every terminal/nonterminal outcome; engine/receipt Beads                |
| False restore success                  | OS handoff starts or commit returns but target is unverified                        | distinguish planned/staged/committed/verified/rolled-back/handoff-accepted/import-unconfirmed; no optimistic boolean; post-commit rescan                                              | failure injection and mobile handoff state tests; restore/mobile Beads                          |
| False rollback success                 | rollback attempted but original state not proven restored                           | rollback receipts include item outcomes; verify restored snapshot; unresolved state is terminal failure requiring recovery instructions                                               | rollback-corruption and interruption tests; restore Beads                                       |
| Dependency/supply-chain compromise     | mutable action/package/fork revision changes build behavior                         | exact versions/SHAs, frozen lock, Lix merge pins, checksum/provenance checks, full-history secret scan, focused fork review                                                           | deterministic clean CI and dependency audit; `GC-FND.2`, `GC-FND.6`, QA Beads                   |

## Archive handling invariants

Before any extraction or restore write:

1. parse central metadata with bounded counts/sizes;
2. reject encrypted/unsupported/ambiguous entries unless a reviewed format
   explicitly handles them;
3. normalize names using the target platform policy without creating paths;
4. reject absolute, traversal, drive/UNC, NUL, separator, case-fold and Unicode
   collisions;
5. reject links and special files by default;
6. ensure declared size/ratio totals are within configured limits using
   overflow-safe arithmetic;
7. create an isolated staging root through the host adapter;
8. stream each declared entry once while enforcing actual byte limits and hash;
9. reject missing, extra, duplicate, truncated, oversized, or mismatched data;
10. close and independently verify staged output before publication/commit; and
11. never execute or import code merely because it was inside the archive.

ZIP library path sanitization is defense in depth, not the GameCarry policy
authority. Tests must exercise the policy independently of one library's current
behavior.

## Filesystem and restore invariants

- Plans contain logical root IDs and relative paths, not ambient absolute paths.
- Only host-issued handles authorize effects.
- Validation and execution use the same normalized path policy.
- Enumeration does not follow links unless a later narrowly reviewed artifact
  kind explicitly requires and contains them.
- No silent overwrite exists; every conflict has an allowed explicit policy.
- Staging and rollback data live outside the destination being replaced.
- Atomic replacement is used only when the adapter reports it for the actual
  filesystem/provider. Otherwise use a journal and report weaker guarantees.
- Cancellation stops new work, safely closes active writes, and never publishes
  a success filename/receipt.
- Recovery instructions survive process restart when a journaled operation is
  incomplete.

## Plugin and LLM invariants

- A valid manifest is data, not permission.
- A requested capability is not a granted handle.
- Unknown operational fields, capabilities, transforms, and major versions fail
  closed.
- Downloaded plugins cannot execute JS, Node, shell, Swift, Kotlin, Java, or
  arbitrary native code.
- Trust level is stored and displayed separately from validation result.
- GeneratedCandidate stays dry-run-only until an explicit promotion action.
- Probes collect metadata and selected snippets by policy; file contents are not
  uploaded by default.
- Home-directory segments, account IDs, tokens, and sensitive names are redacted
  before prompts/diagnostics where possible.
- An LLM cannot disable exclusions, expand grants, decide trust, or perform
  writes.

## Credential and cloud invariants

- Installed-app OAuth uses authorization code with Proof Key for Code Exchange
  (PKCE), which prevents a stolen redirect code from being redeemed without the
  one-time secret held by the initiating app.
- Scopes are least privilege and provider-specific.
- Refresh tokens live only behind an OS secure-storage adapter; access tokens
  are short-lived and redacted.
- Tokens never enter `.gpb`, `.gcp`, versioned catalog JSON, receipts, logs,
  crash reports, telemetry, tests, screenshots, or LLM prompts.
- Resumable upload IDs may be persisted only if they are not bearer credentials;
  sensitive provider state receives the same treatment as tokens.
- Downloaded bytes are untrusted until GameCarry verification succeeds.
- Encryption is not improvised. Any encrypted-bundle design requires a separate
  cryptographic ADR, reviewed construction, test vectors and recovery story.
- GameCarry Cloud is optional. Account, billing, or first-party-cloud status
  cannot authorize or disable local, removable, or third-party storage work.
- Cloud metadata procedures never carry archive bytes. Upload and download use
  short-lived capabilities scoped to one account, object, method, size, and
  expiry.
- Authentication, operation permission, and archive ownership are separate
  checks. An archive ID, object key, provider URL, or role name is not
  authority.
- An uploaded object is not published until the service independently observes
  the expected size and digest and records the metadata publication state.
- Deletion binds the account, archive, expected digest, idempotency key, and
  durable observed outcome. Unknown provider state never becomes `deleted`.
- A browser download is not a restore. Only a trusted app can verify the bundle
  and produce a local restore plan and receipt.

## Truthful operation states

Avoid a single `success: true` for multi-phase work. Receipts must distinguish
at least the states relevant to the operation:

```text
planned
approved
staging
created-unverified
verified
publication-pending
published
commit-pending
committed-unverified
restored-and-verified
handoff-accepted-import-unconfirmed
cancelled
failed-no-effect
failed-partial-recovery-required
rolled-back-and-verified
rollback-failed-recovery-required
```

Not every receipt uses every state, but it must never skip evidence it does not
have. Examples:

- closing a ZIP is not verification;
- local verification is not cloud publication;
- provider commit is not content verification after download;
- starting an OS open/share intent is not proof the game imported an artifact;
- attempting rollback is not proof the original state was restored; and
- one successful item does not make a partially failed batch successful.

User-facing text is derived from typed outcome/evidence. UI/CLI code does not
upgrade uncertain states for convenience.

## Privacy and diagnostic rules

- Logs/receipts use logical IDs and redacted paths unless exact paths are
  explicitly needed for local troubleshooting.
- Secret values are never printed, even when validation rejects them.
- Diagnostics preserve stable codes and safe source locations/JSON paths.
- Telemetry is absent by default until a separate privacy decision defines an
  opt-in, minimization and retention contract.
- Synthetic redistributable fixtures are preferred over real user trees.
- Crash artifacts and audit packets are scanned before publication.

## Security verification strategy

Every control should have the smallest proof at its owner plus adversarial
integration coverage:

- unit/property tests for path normalization, versioning and state machines;
- synthetic filesystem/provider fakes for races, failures and cancellation;
- malicious `.gpb`/`.gcp` corpora;
- deterministic planning and generated-output hashes;
- strict TypeScript and classic-runtime checks where Haxe/Genes boundaries
  change;
- Electron configuration/RPC policy tests;
- Expo/native conformance tests when adapters exist;
- token canaries and redaction checks;
- dependency/provenance/secret gates in CI; and
- real device/game acceptance before portability claims ship.

A test that merely expects a current library error message is not a security
invariant. Assert GameCarry's stable code, state, path/effect outcome and
transaction result.

## Current bootstrap posture

The repository currently proves typed contracts, strict deterministic Haxe/Genes
output, a minimal CLI, and declarative manifest validation. It does not yet
claim archive extraction, host capability containment, backup, restore, cloud
credentials, Electron isolation, or mobile import are implemented.

Those claims become true only when their Beads close with the evidence above.
Documentation is a constraint on future implementation, not substitute evidence.

## Review and maintenance

Revisit this model when:

- a new privileged adapter/provider or executable extension is proposed;
- archive/encryption/bundle major versions change;
- a new platform/filesystem semantics enters support;
- telemetry or remote service behavior is added;
- a real incident or adversarial fixture invalidates an assumption; or
- a Bead proposes weaker guarantees than this baseline.

Security-significant changes update this document or add a superseding ADR, name
affected threats, and include independent review before merge.
