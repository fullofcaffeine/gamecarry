# Cafops stage-zero bootstrap

This directory lets a new GameCarry contributor acquire the one runtime needed
to start Cafops without first installing Node globally. The default command is
read-only:

```bash
./bootstrap/cafops-bootstrap.sh plan
```

The plan names the selected operating system and CPU, the exact Node archive,
its expected size and SHA-256 digest, the Node release signer, the bundled
bootstrap program, and the user-local installation root. It does not download or
create anything.

To perform that exact bootstrap and then check it independently:

```bash
./bootstrap/cafops-bootstrap.sh apply
./bootstrap/cafops-bootstrap.sh verify
```

`apply` installs immutable versions side by side and changes one `current`
symbolic link only after the candidate runtime and bootstrap bundle pass their
checks. The previous release remains available if a later upgrade is
interrupted. Repeating `apply` leaves the managed runtime, release, and current
link unchanged; it appends an `already-converged` evidence receipt.

The installed launcher removes `NODE_OPTIONS` and `NODE_PATH` before it starts
Node. These variables can make Node load unreviewed code before Cafops starts.
The launcher must therefore ignore values inherited from the calling shell.

This hardened launcher uses a new `launcher-v2` release identity. The new
identity prevents old launcher bytes from sharing a release directory with the
new bytes. Cafops can then install and verify the change as an ordinary,
immutable release instead of editing an existing release in place.

Only one `apply` may publish into a bootstrap root at a time. The launcher takes
an atomic directory lock before checking or changing managed state. A live owner
makes a competing apply fail closed; a lock owned by a dead process is removed
and recovered. Private attempt directories are removed on success, failure, or
interruption.

Each installed Node directory also carries the SHA-256 identity of the signed
archive that admitted it. The lock separately pins the `bin/node` digest from
each archive, so a later repair or release switch re-hashes the executable
rather than trusting the marker or version text alone. The exact bootstrap
bundle, launcher, and release links must also agree with the lock. Replacing an
existing `current` link uses the host platform's no-follow atomic rename, so the
new link cannot accidentally be moved inside the previous release directory.

## What is trusted and checked

The checked-in [`bootstrap.lock`](./bootstrap.lock) is the reviewed trust input.
It pins four Node 22.22.0 builds: macOS and Linux on arm64 and x64. For the
selected platform, the launcher performs this sequence:

1. download one exact Node release public key and verify its pinned size,
   SHA-256 digest, and full fingerprint;
2. download Node's clear-signed checksum document and verify its pinned size,
   SHA-256 digest, PGP signature, and signer fingerprint;
3. require the signed checksum and the checked-in lock to agree on the selected
   Node archive;
4. download that archive over HTTPS and verify its exact size and SHA-256;
5. reject unsafe archive paths, extract into an isolated candidate directory,
   verify the pinned `bin/node` digest, and run the candidate only to confirm
   its exact version;
6. verify the local `cafops-bootstrap.mjs` bytes against the lock; and
7. assemble a new release completely before atomically switching `current`.

The release signer is a Node.js release-team key. Node documents the signed
checksum verification flow in its
[binary-verification guide](https://github.com/nodejs/node#verifying-binaries),
and the exact public keys and fingerprints live in the
[Node.js release-keys repository](https://github.com/nodejs/release-keys).

The lock is a strict tab-separated data file rather than JSON because it must be
read before Node exists. Requiring `jq`, Python, or another JSON runtime here
would merely move the circular prerequisite. The shell validates the complete
closed record shape and never executes the lock with `source` or `eval`.

## Minimal starting requirements

Stage zero deliberately keeps the floor visible. It requires a supported macOS
or Linux user account, `/bin/sh`, HTTPS trust roots, `curl`, GnuPG, `tar` with
xz support, a SHA-256 tool (`shasum` or `sha256sum`), and ordinary POSIX file
utilities. `apply` fails with the name of a missing command. It does not install
with `sudo`, mutate a system package manager, or choose a `latest` release.

Set `CAFOPS_BOOTSTRAP_ROOT` to use another absolute, non-system installation
root. The launcher resolves the nearest existing ancestor to one physical
canonical path before it creates anything. System prefixes, lexical aliases such
as `/tmp/../etc`, shell-syntax characters, a symbolic-link ancestor, and
symbolic links at managed cache/version/release/receipt boundaries are rejected.
The installed `cafops` launcher finds Node and its bundle relative to its own
release directory; it never embeds the operator-supplied root as shell source.
Local paths are shown to the operator but never copied into the receipt.

## Receipt boundary

The small `gamecarry.cafops-bootstrap-receipt@1` record says which verified Node
archive and executable, signed checksum document, signer, bundle, and platform
the native bootstrap admitted. It deliberately contains no command, host path,
secret, stdout, or broad “workstation ready” claim.

This is bootstrap evidence, not the general Caf action receipt path. GCOPS-6
will bind effectful operations to a typed Caf `Action`, policy decision,
per-effect evidence, and terminal `Receipt`. The separate `cafops dev verify`
flow will also observe the full Node, pnpm, Lix, Haxe, Git, Beads, source-lock,
and repository-build posture before it can call the developer environment
converged.

## Tests

```bash
pnpm test:bootstrap
```

The routine test is network-free. It checks shell syntax and executable mode,
runs the documented launcher directly, verifies that `plan` and failed `verify`
do not create state, rejects a changed bundle and an unknown lock record,
rejects unsafe, aliased, shell-shaped, and symbolic-link managed roots, rejects
a changed Node executable even when it reports the expected version, proves a
second apply does not rewrite managed state, exercises an atomic switch away
from a previous release, rejects a competing live writer, recovers a dead-owner
lock, removes failed attempt state, scans the receipt for a secret canary and
local path, and runs an independent verification. A preload canary also proves
that inherited `NODE_OPTIONS` and `NODE_PATH` cannot run code before Cafops.

The initial real-host proof additionally downloaded the official macOS arm64
archive, verified the pinned PGP chain, installed it in an isolated `/tmp` root,
repeated apply with no managed-state changes, and verified the current release.
That evidence is recorded in the GCOPS-5 Bead; routine CI does not redownload a
25 MiB runtime.
