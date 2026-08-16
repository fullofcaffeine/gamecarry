# GameCarry Beads commands

Use `scripts/beads/bd.sh` for every Beads command. The wrapper verifies the
reviewed client version and opens the shared database in read-only mode before
it permits an operation.

## Project preflight

The upstream `bd preflight` command checks the Beads source repository. Its
default checks use Go, `golangci-lint`, and Beads release files. Those checks do
not describe this Node, Haxe, and TypeScript repository.

GameCarry therefore handles only the `preflight` subcommand in its reviewed
wrapper:

```sh
scripts/beads/bd.sh preflight --check
scripts/beads/bd.sh preflight --check --json
```

The project preflight runs the existing `pnpm ci:verify` contract. It also
checks two Beads-specific repository rules:

- `.beads/issues.jsonl` is a passive export and is not tracked by Git.
- `CLAUDE.md` is a relative symlink to `AGENTS.md`.

All other commands still execute through the pinned `bd` binary. The wrapper
does not change the Beads database schema, synchronization model, or task
authority.
