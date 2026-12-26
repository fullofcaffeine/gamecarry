# GameCarry CLI

The CLI is a first-class product surface written in Haxe, routed by `tink_cli`,
and emitted as strict ESM TypeScript by Genes.

## Back up a world folder and get it back

These commands work with one Minecraft: Bedrock Edition world folder that you
name. They do not look for an installed game. Tests use invented worlds. The
[device journey](../../docs/DEVICE_JOURNEY.md) test uses `backup`, `verify`, and
`extract` in one story. [Try a backup](../../docs/TRY_A_BACKUP.md) has the steps
for a person on a Windows PC.

```console
gamecarry backup <world-folder> --to <folder> [--name <file.gpb>]
gamecarry inspect <file.gpb>
gamecarry verify <file.gpb>
gamecarry extract <file.gpb> --to <parent-folder> --name <new-folder>
gamecarry deletePartial <file.partial>
```

Put quotation marks around a path with spaces. The folder after `--to` must
exist. GameCarry never replaces a file or a folder.

### backup

The command reads the world, writes the bundle, reads every byte of it again,
and only then gives it its name. Without `--name`, the name has the name of the
world folder and the time.

It stops before it writes the backup in these cases:

- The folder after `--to` is the world, is inside a world, or is inside the
  folder `com.mojang` of the game. The check uses the file number of each
  folder. So a link, other letter case, or a short Windows name does not hide a
  world. The check cannot see the folders above a network share or above a drive
  letter that starts below a world.
- The folder is not a world, or it has a file that must not be copied. The
  message names the file.
- The world has a `world.lock` file. The game may be running.
- The disk cannot make a hard link. exFAT and FAT32 usually cannot. To find this
  out, the command stores one small file with the name
  `gamecarry-disk-check-<number>.tmp` and deletes it again.

### inspect

The command shows the list in the bundle. It does not check the content.

### verify

The command reads every byte, and compares it with the list in the bundle. Each
run stores a new receipt next to the bundle.

### extract

The command checks the bundle and puts its files into one new folder. This is
not a restore: it does not put a world into Minecraft. The rules for the folder
after `--to` are the same as for a backup.

### deletePartial

If a backup stops late, a complete or damaged file can stay with a name that
ends with `.partial`. The message shows its name and size and says what it is.
GameCarry does not delete it by itself. This command deletes exactly the one
file that you name, and refuses a file with another kind of name.

### Progress and Ctrl+C

On a terminal, the error stream shows the current step and its time. The step is
not a percentage. There is no progress when the output goes to a file or to
another program.

The first Ctrl+C removes the unfinished file and says what is left. The second
Ctrl+C stops at once.

If the reader of the output closes early, as in
`gamecarry backup ... | head -3`, GameCarry drops the rest of the text. The work
continues to its end, and the exit code is still the result of the command.

### JSON

With `--json`, a command prints one object: `schemaVersion` (for example
`gamecarry.backup@1`), `status`, `exitCode`, `result`, and `problem`. It has
file names and paths relative to the world, but no other path. If the options
themselves are wrong, `schemaVersion` can be `gamecarry.commandLine@1`.

### Exit codes of these commands

|  Code | Status            | Meaning                                                                          |
| ----: | ----------------- | -------------------------------------------------------------------------------- |
|   `0` | `done`            | The work is complete.                                                            |
|   `2` | `usage`           | The command line is wrong. This is also the code for an unknown command.         |
|   `3` | `refused`         | The work did not start. There is no new backup or folder.                        |
|   `4` | `stopped`         | The work started and did not finish. The message says what is still on the disk. |
|   `5` | `damaged`         | The file is not a bundle, or its content is wrong.                               |
|  `70` | `internalFailure` | An unexpected error in GameCarry.                                                |
| `130` | `cancelled`       | You stopped the work with Ctrl+C.                                                |

## One file

The tool ships as one file, `dist/gamecarry.cjs`. It needs only Node 22. Build
it with:

```sh
pnpm install --frozen-lockfile
pnpm --filter @gamecarry/cli build:dependencies
pnpm --filter @gamecarry/cli build
```

Haxe and Genes write TypeScript, `tsc` checks and compiles it, and esbuild joins
the modules, two ZIP libraries, and the Minecraft description into the file. The
reproducible-build check compares this file from two clean builds.

The build also writes `dist/THIRD_PARTY_NOTICES.txt`, with the license text of
each library that is really in the file. Nobody keeps this list by hand:
`build-program.mjs` reads it from the result of esbuild and from the source maps
of the compiled Haxe. A library without a license text stops the build. A
download must contain both files.

Each bundle records the SHA-256 of the program that made it. `backup` calculates
it from the running file, so it covers all the code above. It does not cover
Node itself. The separate modules in `dist` have no such file, so a backup with
them is refused.

## Doctor

`gamecarry doctor` checks whether the current CLI runtime can safely begin
ordinary GameCarry work. It does not scan game installations or read game data.
The Node probe observes only:

- the running Node version;
- the operating-system family and architecture;
- whether a disposable file can be created and removed in the runtime's
  temporary directory; and
- providers actually compiled into this CLI build.

The report has an empty provider list. The commands above always use a local
folder, and there is no other provider to select.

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

## Exit codes of `doctor`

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
