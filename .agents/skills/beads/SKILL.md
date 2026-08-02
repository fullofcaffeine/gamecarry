---
name: beads
description: Use Beads (`bd`) safely for durable task tracking, dependencies, blockers, handoff, and shared memory. Trigger for every Beads operation in GameCarry, including finding, claiming, creating, updating, closing, or recovering work. Requires the reviewed GameCarry client/schema preflight and includes recovery from a database migrated by a newer client.
---

# Beads in GameCarry

Use Beads as the durable source of truth for task identity, status, ownership,
dependencies, and completion. Supporting artifacts are welcome: architecture
documents, design notes, evidence packets, decision logs, and disposable local
scratch can explain or support a Bead. Link or summarize durable conclusions in
the relevant Bead. Do not use a Markdown checkbox list as a competing task
tracker, and use `bd remember` rather than `MEMORY.md` for knowledge that must
be discoverable across agents, accounts, or sessions.

## Mandatory preflight and command route

Before the first Beads operation, and before the first write after compaction or handoff, run:

```bash
scripts/beads/bd.sh check
```

Continue only when it reports the reviewed executable/build and a successful read-only database open. For every GameCarry Beads command, use this wrapper:

```bash
scripts/beads/bd.sh prime
scripts/beads/bd.sh ready
scripts/beads/bd.sh show <id>
scripts/beads/bd.sh update <id> --claim
scripts/beads/bd.sh create "Short title" --description="Why this exists and what is required" --type=task --priority=2
scripts/beads/bd.sh close <id> --reason="Completed"
```

### Linked worktrees whose branch predates the wrapper

An older linked worktree may legitimately not contain `scripts/beads/bd.sh`
yet. Do not bypass the Git hook, copy the database, or fall back to an ambient
`bd`. Resolve the primary worktree from Git's shared directory and use its
reviewed wrapper against the one authoritative GameCarry database:

```bash
common_dir=$(git rev-parse --git-common-dir)
case "$common_dir" in
  /*) ;;
  *) common_dir="$(git rev-parse --show-toplevel)/$common_dir" ;;
esac
primary_root=$(CDPATH= cd -- "$common_dir/.." && pwd)
"$primary_root/scripts/beads/bd.sh" check
"$primary_root/scripts/beads/bd.sh" <command>
```

The managed Git hooks perform this resolution automatically. If neither the
current worktree nor the primary worktree has the reviewed wrapper, stop and
repair the Beads toolchain from the primary worktree before committing.

When the linked branch already contains the wrapper, the wrapper itself still
resolves Git's common directory and runs `bd -C` against the primary worktree.
Do not initialize or copy a second `.beads` database into the linked worktree.

The read-only handshake prevents both failure directions: an older client cannot touch a newer database, and a newer client cannot silently migrate an older database during ordinary work.

Do not write through another `bd` path, `go run`, `yarn bd`, `pnpm bd`, `npx bd`, an agent-bundled executable, a temporary source build, or `--ignore-schema-skew`. Prefer `--json` for machine parsing. Never use interactive `bd edit`.

After the check, run `scripts/beads/bd.sh prime` and treat its live output as
the authoritative workflow guide. Inspect and claim an existing Bead, or create
one, before implementation. If Beads itself is unavailable, perform only the
bounded recovery needed to restore it, then record and claim that repair as
soon as the check succeeds.

## If the preflight fails

1. Stop all Beads writes. Preserve the exact error, `command -v bd`, `bd version`, repository path, and database schema numbers.
2. Check other PATH entries, repository/package-manager shims, agent bundles, source builds, and installation timestamps. A database created on this machine can still be migrated by a different executable on this machine.
3. Check the latest published Beads release. If it supports the database, install that exact reviewed release.
4. If the release is too old, read the current Beads source's complete contributor instructions, select an exact revision containing the required migrations, and build it in an isolated detached worktree using the canonical `make build` target.
5. Before replacing anything, prove the candidate:

```bash
/path/to/candidate/bd -C "$PWD" --readonly info --json
/path/to/candidate/bd -C "$PWD" --readonly ready --json
```

6. Only with explicit authority, back up the installed executable, record old/new versions and SHA-256 hashes, install canonically, update the reviewed build in `scripts/beads/bd.sh`, and rerun its `check` command.

Never downgrade or edit `schema_migrations`, copy a database backward, or use `.beads/issues.jsonl`/`bd import` as a schema repair. `--ignore-schema-skew` is permitted only with `--readonly` for bounded diagnosis, never normal work.

## Explicit migrations

An ordinary issue command must never be the first operation performed by a newer client. A genuine schema upgrade is separate toolchain work: inspect it, coordinate one authoritative migrator when a remote exists, back up, use the explicit migration path documented by that Beads revision, push/adopt as required, and update all participating clients.

## Durable ownership

Use Beads for shared tasks, dependencies, blockers, discovered follow-up, and work that must survive thread reset or handoff. Do not mutate or close work that is not actually complete.

At handoff, follow the `bd prime` close protocol: close only completed Beads,
run relevant quality gates, inspect Git status, and report remaining work.
