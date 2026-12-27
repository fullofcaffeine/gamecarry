# GameCarry CLI

The CLI is a first-class product surface written in Haxe, routed by `tink_cli`,
and emitted as strict ESM TypeScript by Genes.

## The command `gamecarry`

A person and a script use GameCarry only with the command `gamecarry`. The
command is the contract. These parts stay the same when the program behind the
command changes:

- the name `gamecarry`, and the names of its commands and options;
- standard output: the result as text, or one JSON object with `--json`;
- standard error: the current step on a terminal, and the messages after Ctrl+C;
- standard input: GameCarry never reads it and never asks a question;
- the exit codes in the two tables below;
- Ctrl+C: the first one stops the work and removes the unfinished file, and the
  second one stops at once.

Today the program is one JavaScript file, `gamecarry.cjs`, and Node.js runs it.
Two small launchers, `gamecarry` and `gamecarry.cmd`, find Node.js and start the
program. They give the arguments to the program without a change, and they have
no other logic. The exit code `69` is the only one from a launcher. It means
that the program could not start, because Node.js 22 or later is missing or the
program file is not next to the launcher. The message says what to do.

The source is Haxe, and Haxe can make a program for other systems than Node.js.
If a later version does that, the folder has other files, and the command is the
same. So a script, a test, or a text for a person must not start `gamecarry.cjs`
with `node`.

### Get the command

There is no download and no installer. A developer builds the command from this
repository:

```sh
pnpm install --frozen-lockfile
pnpm --filter @gamecarry/cli build:dependencies
pnpm --filter @gamecarry/cli build
```

The result is the folder `apps/cli/dist/bin`:

| File                      | Content                                          |
| ------------------------- | ------------------------------------------------ |
| `gamecarry`               | The launcher for macOS and Linux.                |
| `gamecarry.cmd`           | The launcher for Windows.                        |
| `gamecarry.cjs`           | The program.                                     |
| `THIRD_PARTY_NOTICES.txt` | The license text of each library in the program. |

GameCarry does not change the settings of your computer. You tell your terminal
where the folder is. This line is for one terminal window only:

```sh
export PATH="$PWD/apps/cli/dist/bin:$PATH"         # macOS and Linux
```

```powershell
$env:Path = "$PWD\apps\cli\dist\bin;$env:Path"      # Windows PowerShell
```

Then `gamecarry doctor` works in each folder.

For another computer, copy the folder with all its files, and use the same line
with the place of the copy. That computer needs Node.js 22 or later, and nothing
else. On macOS and Linux, a link to `gamecarry` in a folder of your search path
also works.

- A ZIP program or a copy from Windows can remove the mark that makes
  `gamecarry` a program on macOS and Linux. `chmod +x gamecarry` in the folder
  sets it again.
- The folder has no PowerShell script, because Windows does not run an unsigned
  one by default. PowerShell starts `gamecarry.cmd`.
- After Ctrl+C, the Windows command prompt can ask `Terminate batch job (Y/N)?`.
  The two answers have the same result. A `.cmd` file cannot prevent the
  question.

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
gamecarry mcworld <file.gpb> --to <folder> [--name <file.mcworld>]
gamecarry delete-partial <file.partial>
```

Put quotation marks around a path with spaces. The folder after `--to` must
exist. GameCarry never replaces a file or a folder.

### Help and version

```console
gamecarry --help          # all commands, the options, and the limits
gamecarry help backup     # one command. gamecarry backup --help is the same.
gamecarry --version       # the same as gamecarry version
```

If a name has a small error, the message suggests the command: after
`gamecarry verfy`, it asks `Did you mean gamecarry verify?`.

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
after `--to` are the same as for a backup. An unfinished file, with a name that
ends with `.partial`, is refused.

### mcworld

The command makes a `.mcworld` file from a backup of one world. Minecraft
imports a world from such a file. It is a ZIP file that starts with the content
of the world folder.

This file is for the import in Minecraft. GameCarry did not import it, and
cannot see whether Minecraft accepts it. Nobody has opened a file from this
command in a real Minecraft yet. Test it with a throwaway world first, and keep
the backup.

- The command checks every byte of the backup. Then it opens the backup again,
  compares its fingerprint with the check, and writes the files from the same
  open file.
- The new file has every world file of the backup, and no other file. A backup
  never has `world.lock`. The file `db/LOCK` belongs to the database of the
  world, so it stays if the backup has it.
- Before the file gets its name, the command reads it again completely. It
  compares each path, size, and SHA-256 with the list in the backup. The
  complete file must also have the same bytes that the command wrote.
- The same world files give the same names, contents, and order on each system.
  Only the same version of GameCarry and Node.js gives a file with the same
  bytes.
- The file is a ZIP file with normal compression. A program can read it from the
  front to the back, without the list at the end of the file. For a file above 4
  GB, this is not tested and can fail in some programs.
- Without `--name`, the file gets the name of the backup.
- A backup of a pack, of another game, or of an incomplete world is refused.

The rules for the folder after `--to` are the same as for a backup, and the disk
must support hard links. If the work stops, the command deletes its unfinished
file.

### delete-partial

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

### Color

On a terminal, the first line of a result has a color. Green is for complete
work. Yellow is for work that did not start, or that you stopped. Red is for
work that did not finish, a damaged file, and an error in GameCarry. The
headings of the help are bold. The text is the same with and without color.

A file or another program gets no color, and JSON never has one. To turn color
off on a terminal, set the environment variable `NO_COLOR` to a value such as
`1`.

### JSON

With `--json`, a command prints one object: `schemaVersion` (for example
`gamecarry.backup@1`), `status`, `exitCode`, `result`, and `problem`. It has
file names and paths relative to the world, but no other path. If the options
themselves are wrong, `schemaVersion` can be `gamecarry.commandLine@1`. For
`delete-partial`, it is `gamecarry.deletePartial@1`, and its problem codes start
with `deletePartial.`. These names are older than the present name of the
command, and they do not change.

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

## One program file

The program is one file, `gamecarry.cjs`. Haxe and Genes write TypeScript, `tsc`
checks and compiles it, and esbuild joins the modules, two ZIP libraries, and
the Minecraft description into the file. The reproducible-build check compares
the folder `dist/bin` from two clean builds.

The build also writes `THIRD_PARTY_NOTICES.txt`, with the license text of each
library that is really in the file. Nobody keeps this list by hand:
`build-program.mjs` reads it from the result of esbuild and from the source maps
of the compiled Haxe. A library without a license text stops the build. A copy
of the folder must contain this file.

Each bundle records the SHA-256 of the program that made it. `backup` calculates
it from the running program file, so it covers all the code above. It does not
cover Node.js, and it does not cover the launcher. The launcher is not a part of
the program: it only starts it. The separate modules in `dist` have no such
file, so a backup with them is refused.

The launchers are in `launcher/`. The build copies them and gives each one the
line ends of its system.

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

`gamecarry operation-event <json>` accepts one shared operation event. The CLI
validates every known field before it prints any value. This command is for
developers, so the help does not list it.

Use `--json` to print the canonical wire object. Without `--json`, the command
prints one human progress line. Invalid input returns exit code `2` and a stable
message that does not echo the rejected JSON.

This command formats an event. It does not start an operation or prove that a
terminal receipt exists. See
[`docs/OPERATION_EVENTS.md`](../../docs/OPERATION_EVENTS.md) for the event
model.
