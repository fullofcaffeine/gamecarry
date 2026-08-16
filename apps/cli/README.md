# GameCarry CLI

The CLI is a first-class product surface written in Haxe, routed by `tink_cli`,
and emitted as strict ESM TypeScript by Genes.

## Doctor

`gamecarry doctor` checks whether the current CLI runtime can safely begin
ordinary GameCarry work. It does not scan game installations or read game data.
The Node probe observes only:

- the running Node version;
- the operating-system family and architecture;
- whether a disposable file can be created and removed in the runtime's
  temporary directory; and
- providers actually compiled into this CLI build.

The current foundation build reports an empty provider list rather than
advertising the local-storage adapter before that adapter is merged and wired
into the CLI.

Use `--json` for the stable `gamecarry.doctor@1` result:

```console
$ gamecarry doctor --json
{"schemaVersion":"gamecarry.doctor@1","status":"healthy","exitCode":0,...}
```

The report separates facts observed at runtime from build provenance embedded
from `config/toolchain.json`. For example, `runtimeNode` is the process that is
actually executing the command, while `toolchain.build.node` is the reviewed
version required by this build. A mismatch is reported as degraded instead of
silently presenting the runtime as healthy.

“Deterministic” means the same observations produce the same field order,
classification, output text, and exit code. Runtime facts such as operating
system and Node version are expected to differ between machines.

## Exit codes

| Code | Status            | Meaning                                                                           |
| ---: | ----------------- | --------------------------------------------------------------------------------- |
|  `0` | `healthy`         | Required checks passed without diagnostics.                                       |
| `10` | `degraded`        | The command can run, but a version mismatch or optional warning needs attention.  |
| `20` | `unsupported`     | A required platform capability, such as writable temporary space, is unavailable. |
| `70` | `internalFailure` | An unexpected doctor implementation failure prevented a trustworthy result.       |

Human output is formatted from the same typed report used for JSON. Internal
failures use a stable diagnostic and never copy the original exception, path, or
host message into the report.

## Operation event formatting

`gamecarry operationEvent <json>` accepts one shared operation event. The CLI
validates every known field before it prints any value.

Use `--json` to print the canonical wire object. Without `--json`, the command
prints one human progress line. Invalid input returns exit code `2` and a stable
message that does not echo the rejected JSON.

This command formats an event. It does not start an operation or prove that a
terminal receipt exists. See
[`docs/OPERATION_EVENTS.md`](../../docs/OPERATION_EVENTS.md) for the event
model.
