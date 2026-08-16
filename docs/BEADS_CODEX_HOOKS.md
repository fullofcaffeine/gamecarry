# Beads context hooks in Codex

Codex can run a repository command at specific points in a conversation. These
callback points are called **hooks**. GameCarry uses them to refresh the Beads
task-tracking instructions automatically, so an agent is less likely to work
with stale issue or handoff guidance.

This integration has two separate owners:

- Codex provides the hook mechanism and displays messages such as
  `UserPromptSubmit hook (completed)`.
- Beads installs the callback configuration through `bd setup codex` and
  provides the `codex-hook` command that returns the current `bd prime`
  guidance.

The checked-in configuration is [`.codex/hooks.json`](../.codex/hooks.json).
GameCarry routes every callback through the reviewed `scripts/beads/bd.sh`
wrapper rather than an arbitrary `bd` executable.

## What happens when a prompt is submitted

When a user sends a message, Codex runs:

```sh
scripts/beads/bd.sh codex-hook UserPromptSubmit
```

The command prints the current Beads workflow context. Codex adds that text to
the agent's input before the agent answers. The visible message
`UserPromptSubmit hook (completed)` means this context-refresh command finished
successfully.

It does **not** mean that an issue was created, updated, or closed. Injecting
`bd prime` guidance is a context read; actual task changes still require an
explicit wrapped command such as `scripts/beads/bd.sh update` or
`scripts/beads/bd.sh close`.

## Configured lifecycle points

| Hook               | When it runs                                      | Why GameCarry uses it                                            |
| ------------------ | ------------------------------------------------- | ---------------------------------------------------------------- |
| `SessionStart`     | A conversation starts, resumes, or is cleared     | Load the current task workflow before work begins.               |
| `UserPromptSubmit` | The user sends a message                          | Refresh guidance that may have changed since the previous turn.  |
| `PreCompact`       | Before Codex condenses older conversation context | Preserve the current Beads workflow before context is shortened. |
| `PostCompact`      | After context condensation                        | Restore the task guidance into the newly compacted context.      |

These hooks help the agent remember how to use Beads safely. They do not replace
Beads as the task authority, and they do not bypass the required client/schema
preflight before a Beads write.

## Inspecting the integration

Use Codex's `/hooks` command to inspect or temporarily toggle registered hooks.
Review the repository-owned command wiring directly in `.codex/hooks.json`.
Before running any manual Beads operation, follow the project contract:

```sh
scripts/beads/bd.sh check
scripts/beads/bd.sh prime
```

The first command verifies the reviewed client and database schema without
performing an ordinary task write. The second prints the live workflow context
that the hooks keep available to the agent.
