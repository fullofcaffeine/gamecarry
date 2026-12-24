<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/brand/gamecarry-wordmark-dark.svg">
    <img src="assets/brand/gamecarry-wordmark-light.svg" alt="GameCarry logo: a carry case with a window that shows hills, a path, and a sun, next to the name GameCarry" width="360">
  </picture>
</p>

# GameCarry

**Carry the world. Keep the proof.**

GameCarry is local-first software that backs up, checks, moves, and restores
game worlds. It starts with Minecraft: Bedrock Edition.

> **Status: early development.** You cannot back up or restore a world with
> GameCarry yet, and there is no download. Today the repository contains tested
> libraries and a desktop app that can check an existing GameCarry bundle. The
> first release in progress is a command-line tool. See
> [What works today](#what-works-today).

## Why it matters

A Minecraft world can hold years of building. To the computer, it is one folder
on one device. A failed disk, a lost phone, a reinstall, or one wrong click can
remove it.

A copy helps only if it is complete and you can put it back. Most people learn
whether their copy is good on the day they need it. That is too late.

A backup tool that says "done" when the copy is damaged is worse than no tool.
You can delete the original because you believe that the copy is safe. GameCarry
is built to prevent that false success.

## What makes it different

Each point below says what the code does today and what is still a plan.

### Check before you trust

GameCarry does not call a backup good because the copy command ended. After a
bundle is closed, a second reader opens it again. This reader reads every byte
of every file. It compares each size and each SHA-256 fingerprint with the list
inside the bundle.

The result is a separate receipt that says `verified` or `invalid`, with a
reason. A look at the file list is not a check, and GameCarry does not call it
one. This check works today in the libraries and in the desktop app.

### Nothing is overwritten silently

When GameCarry stores a finished bundle in a local folder, it uses a filesystem
operation that fails if the name is already in use. It does not replace the
existing file. This works today.

Commands that change your data have no "overwrite without asking" option. The
restore design keeps the data it replaces, so that a failed restore can go back.
Restore is not built yet.

### A changed world stops the backup

A game can write to a world while a backup reads it. The result is a copy that
mixes old and new data. The GameCarry bundle writer calculates the size and
fingerprint of each file while it copies. If a file does not match the recorded
values, the writer stops and reports `bundle.write.sourceChanged`. It does not
produce a bundle that only looks complete.

The writer does this today. The check that Minecraft is closed before a backup
starts is designed, but it is not connected to a real installation yet.

### No account

GameCarry runs on your computer. It needs no account, no sign-in, and no
subscription. A cloud storage service is planned as an option. It is not
available, and local use will not depend on it.

### Exact words for exact states

`verified`, `sent`, `restored`, and `user-confirmed` are different facts. For
example, on a phone GameCarry can hand a world file to Minecraft. It cannot see
whether Minecraft imported that file. So it reports `sent`, not `restored`,
until you confirm the result.

## What works today

Automated tests cover each item in this list. No item here is a finished product
for players.

| Part                                  | What it does today                                                                                                                                                             |
| ------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Bundle format (`.gpb`)                | A ZIP archive with your files and a manifest. The manifest lists each file with its size and SHA-256 fingerprint. See [the format](docs/BUNDLE_FORMAT.md).                     |
| Bundle writer                         | Creates a closed bundle from a list of files without loading large files into memory. It is not connected to a real game folder yet. See [creation](docs/BUNDLE_CREATION.md).  |
| Bundle inspection and verification    | Reads a bundle safely, checks every byte, and writes a receipt. See [inspection](docs/BUNDLE_INSPECTION.md) and [verification](docs/BUNDLE_VERIFICATION.md).                   |
| Local storage                         | Stores a finished bundle in a folder that you select. It does not replace an existing file. See [the Node adapter](packages/platform-node/README.md).                          |
| Minecraft Bedrock rules for Windows   | Describes where a current Bedrock installation keeps its data, and sorts files into worlds, packs, and data that must not be copied. Tests use made-up data, not a real game.  |
| Desktop app (run from source)         | Lets you select one `.gpb` file and check it. The check runs in a separate process. The window cannot read your files directly. See [the desktop app](apps/desktop/README.md). |
| Command-line tool (`gamecarry`)       | Has three commands: `version`, `doctor`, and `operationEvent`. It has no backup, verify, or restore command yet. See [the CLI](apps/cli/README.md).                            |
| Mobile app and web page (from source) | Early screens only. They contain no finished backup, import, or restore flow.                                                                                                  |

## What is next

The order is fixed. The dates are not.

1. **Command-line tool, in progress.** It will back up, verify, and restore one
   Bedrock world. It will run on Windows and macOS.
2. **Android import and export assistant.** Android does not let one app read
   the private files of another app. So GameCarry cannot scan Minecraft on a
   phone. It will open a bundle that you select and hand a standard Minecraft
   file to Android. You then confirm the import in Minecraft.
3. **iOS.** Possible later, with the same limits as Android.
4. **Optional cloud storage.** Not available. Local use stays complete without
   it.

The
[Minecraft Bedrock capability matrix](docs/minecraft/BEDROCK_CAPABILITY_MATRIX.md)
gives the limits for each platform and the evidence for each limit.

## How it works

```text
  your world folder
        |
        |  1. Copy each file. Record its size and SHA-256 fingerprint.
        |     If a file changes during the copy, stop.
        v
  closed bundle (.gpb)
        |
        |  2. Open the bundle again. Read every byte.
        |     Compare each file with the recorded values.
        v
  receipt: verified or invalid
        |
        |  3. Keep the bundle in a folder, on a drive, or on another device.
        v
  restore to a compatible game            (planned)
  or hand a file to Minecraft on a phone  (planned)
```

Steps 1 and 2 exist as tested libraries. Step 3 works for a local folder. The
connection from a real Minecraft installation to step 1, and the restore step,
are the work in progress.

A bundle keeps an exact copy of your files. It can also hold a standard
Minecraft file such as `.mcworld` for import on another device. The exact copy
stays, because a converted file can lose data.

## Build and test

GameCarry is a [pnpm](https://pnpm.io) workspace. Most of the code is written in
[Haxe](https://haxe.org) and compiled to strict TypeScript.

<!-- PRIVATE-DEPENDENCIES-NOTE: remove this block when both repositories are public. -->

> **Current limit for outside contributors.** Two Haxe dependencies,
> `electron-hx` and `react-native-hx`, are in private repositories at the
> moment. The install step downloads them, so `pnpm install` stops for a person
> who has no access. You can read all of the code, but you cannot build all of
> it yet. This note will go when both repositories are public.

<!-- END PRIVATE-DEPENDENCIES-NOTE -->

You need Node 22.22.0 and pnpm 10.13.1. Rust 1.96.0 is necessary only for one
native helper that is not in use yet.

```sh
corepack enable
pnpm install --frozen-lockfile
pnpm ci:verify
```

`pnpm ci:verify` runs the same checks as the hosted build. It is slow. During
normal work, run the test command of the package that you change. For example:

```sh
pnpm test:contracts
pnpm --filter @gamecarry/engine-hx test
```

To start the desktop app from source:

```sh
pnpm dev:desktop
```

[The development guide](docs/DEVELOPMENT.md) has the full setup, the pinned
tools, and a tour of each package.

## Project layout

| Path        | Contents                                                                             |
| ----------- | ------------------------------------------------------------------------------------ |
| `apps/`     | Programs that people run: command-line tool, desktop app, mobile app, and web page.  |
| `packages/` | Shared libraries: contracts, engine, Minecraft Bedrock rules, storage, and adapters. |
| `docs/`     | Design decisions, the threat model, the bundle format, and the capability matrix.    |
| `tools/`    | Scripts for the checks: secret scan, checksum check, and repeatable-build check.     |

The tests use made-up data. The repository contains no Minecraft game files and
no real worlds.

Start with [the documentation index](docs/README.md). The
[threat model](docs/threat-model/THREAT_MODEL.md) lists what can go wrong and
the control that each risk needs.

## Security

Do not report a security problem in a public issue. Use GitHub private
vulnerability reporting for this repository. [SECURITY.md](SECURITY.md) gives
the steps.

## Contributing

The project is young, and its plans change quickly. Open an issue before you
start a large change. [CONTRIBUTING.md](CONTRIBUTING.md) gives the rules and the
checks.

## License

Copyright (C) 2026 GameCarry contributors.

GameCarry is free software. You can redistribute it and modify it under the
terms of the GNU General Public License, version 3 only (`GPL-3.0-only`). The
full text is in [LICENSE](LICENSE).

GameCarry comes with no warranty. Keep your own copy of each world that is
important to you.

Third-party code keeps its own license. For example,
[`vendor/genes-ts-tooling`](vendor/genes-ts-tooling/README.md) records the
source of the package that it contains.

## Trademarks

GameCarry is NOT AN OFFICIAL MINECRAFT PRODUCT. It is NOT APPROVED BY OR
ASSOCIATED WITH MOJANG OR MICROSOFT.

Minecraft is a trademark of the Microsoft group of companies. Other product
names are the property of their owners. GameCarry uses these names only to say
which games and systems it works with. It contains no Minecraft code, art, or
game files.
