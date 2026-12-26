<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/brand/gamecarry-wordmark-dark.svg">
    <img src="assets/brand/gamecarry-wordmark-light.svg" alt="GameCarry logo: a carry case with a window that shows hills, a path, and a sun, next to the name GameCarry" width="360">
  </picture>
</p>

<p align="center">
  <a href="https://github.com/fullofcaffeine/gamecarry/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/fullofcaffeine/gamecarry/actions/workflows/ci.yml/badge.svg?branch=main" /></a>
  <a href="LICENSE"><img alt="License: GPL-3.0" src="https://img.shields.io/badge/license-GPL--3.0-blue" /></a>
  <a href=".haxerc"><img alt="Built with Haxe 4.3.7" src="https://img.shields.io/badge/Haxe-4.3.7-ea8220" /></a>
</p>

# GameCarry

**Carry the world. Keep the proof.**

Years of play live in one folder, on one device. One dead disk or one lost
tablet can take all of it. GameCarry is being built to copy your game worlds and
saves, prove that the copy is complete, and put them back when you need them.

It is made for many games. Each game is added with a plugin, and Minecraft:
Bedrock Edition is the first.

> **Status: early development.** There is no download. A command-line tool,
> built from source, can back up a world folder and give the files back in a new
> folder. It cannot restore a world into the game yet. See
> [Where it stands](#where-it-stands).

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/desktop-check-dark.gif">
    <img src="assets/screenshots/desktop-check-light.gif" alt="Animation of the GameCarry desktop app. The library shows one game, Minecraft Bedrock, and a space for more games that come through plugins. A person opens the check, selects a backup file, and starts the check. Three stages finish, and the app shows: Backup verified. The person selects a changed copy. The app shows: Backup is not valid. The library then lists both results." width="800">
  </picture>
</p>

The real desktop app, run from source. It checks a good backup, and then a copy
with one changed byte. The world in the backup is made up. A short step stays on
the screen longer than in the app.

## What you can do today

With the command-line tool and a copy of a world folder, you can:

- **Make one backup file** of the world, and keep it on another disk.
- **Check a backup,** also an old one, before you rely on it.
- **Get the files back** in a new folder, and compare them with the world.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/cli-backup-dark.gif">
    <img src="assets/screenshots/cli-backup-light.gif" alt="Animation of the GameCarry command-line tool in four steps. The command backup makes a file from the folder harbor-town and says that every byte was read again and is correct. The command verify says that the backup is good. For a copy with one changed byte, verify says: THE FILE IS NOT A GOOD BACKUP. The command extract writes the files into a new folder, and a comparison with the first folder finds no difference." width="800">
  </picture>
</p>

Real commands with their complete output, and a made-up world. We added the step
names, the note with `#`, the colors, the typing, and the pauses.

You can [try it with a copy of your world](docs/TRY_A_BACKUP.md). Do not make it
your only backup yet.

## Where this is going: one world, all your devices

<p align="center">
  <picture>
    <source media="(prefers-reduced-motion: reduce) and (prefers-color-scheme: dark)" srcset="assets/journey/journey-still-dark.svg">
    <source media="(prefers-reduced-motion: reduce)" srcset="assets/journey/journey-still-light.svg">
    <source media="(prefers-color-scheme: dark)" srcset="assets/journey/journey-dark.svg">
    <img src="assets/journey/journey-light.svg" alt="Simulation with a pretend game. A person builds a lighthouse on an Android tablet and shares the world with GameCarry (planned). The first transfer stops at 58 percent, and GameCarry on a Windows PC refuses the file. The complete file arrives, and GameCarry checks every byte. The world is imported (planned), the same lighthouse is there, and the person adds a windmill. The new backup is checked and goes to a Mac, which keeps it and checks it again." width="800">
  </picture>
</p>

A simulation with a pretend game, not a recording. The checks, the refusal, and
their result words come from a real run of the command-line tool with a made-up
world. The export from the tablet and the import into the game are planned.

## Four rules

GameCarry is built on four rules. The finished parts obey them today, and
[the status page](docs/STATUS.md) shows which parts those are.

**A backup that you can trust.** GameCarry reads the finished backup again, byte
by byte, before it says "verified". You know that the copy is good before the
day you need it.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/desktop-check-damaged-dark.png">
    <img src="assets/screenshots/desktop-check-damaged-light.png" alt="The desktop app after a check of a changed copy. The three stages are complete. The result says: Backup is not valid. A file in this backup does not match its fingerprint. Do not rely on this copy." width="720">
  </picture>
</p>

One changed byte is enough. The app says what is wrong and what to do.

**Nothing replaced without your decision.** GameCarry does not overwrite a
backup or a world silently. If something is in the way, it stops and tells you.

**No half-copied world.** If files change while GameCarry copies them, it stops.
You do not get a copy that only looks complete.

**No account.** GameCarry runs on your own computer, with no sign-in and no
subscription. Your worlds stay where you put them.

## One tool, many games

The steps of a safe backup are the same for every game: copy, check, keep,
restore. What changes is where a game keeps its data and which files matter. So
GameCarry keeps the two apart. The shared engine is not written for any one
game. A plugin tells it about one game:

- where the game keeps its data on each system;
- which files are worlds or saves, and which to leave out, such as caches;
- what must be true first, for example that the game is closed;
- how and where the data can go back.

**A plugin is a description, not a program.** It contains no code. It can only
name actions from a fixed list, and GameCarry decides whether to allow each one.
This makes a plugin easy to review, and safer to accept from another person.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/desktop-library-dark.png">
    <img src="assets/screenshots/desktop-library-light.png" alt="The library of the desktop app. A shelf shows a cover for Minecraft Bedrock with the text Plugin built in. The next space says: More games. They come through plugins. Below the shelf, a list shows the two checks of this session." width="720">
  </picture>
</p>

A few games need more than a description. For those, reviewed code ships inside
GameCarry. Minecraft uses both.

**Today,** the plugin format, its checker, and a test kit with made-up games
exist. You cannot install a plugin yet, and Minecraft is the only real game in
progress. A second game is planned, to prove that the design is not tied to
Minecraft. Read [how plugins work](docs/PLUGIN_MANIFEST.md) and see
[an example](packages/contracts-hx/examples/plugins/minimal-synthetic.json).

## Where it stands

- **Works today, from source.** A command-line tool copies one Minecraft:
  Bedrock Edition world folder into a backup file (`.gpb`, a "bundle") and
  checks every byte. It can list, check, and extract a bundle, and it never
  replaces a file. A desktop app checks a bundle that exists. We tested these
  parts with made-up worlds only.
- **Not possible yet.** There is no download. GameCarry cannot put a world back
  into Minecraft, and it cannot import a world on Android.
- **Being built now.** The first release of the command-line tool. On Windows,
  it will also find the worlds of an installed game and restore them. On a Mac,
  it works with a world folder that you copied there, and with bundles.
- **Later.** Plugins that you can install, and a second game. An Android
  assistant that hands a world file to Minecraft, because Android does not let
  one app read the files of another app. Possibly iOS. An optional cloud storage
  service; local use will not depend on it.

[The status page](docs/STATUS.md) has the details and the limits for each
platform.

## Build and test

GameCarry is a [pnpm](https://pnpm.io) workspace. Most code is written in
[Haxe](https://haxe.org) and compiled to strict TypeScript. You need Node
22.22.0, pnpm 10.13.1, and Rust 1.96.0 with `rustfmt`.

```sh
corepack enable
pnpm install --frozen-lockfile

# Build the command `gamecarry` in the folder apps/cli/dist/bin
pnpm --filter @gamecarry/cli build:dependencies
pnpm --filter @gamecarry/cli build

# Build the parts of the desktop app once, then start it.
pnpm --filter @gamecarry/desktop build:dependencies
pnpm dev:desktop

# Run all checks that need only public code. This is slow.
pnpm --filter @gamecarry/web-react-proof exec playwright install chromium
pnpm ci:verify:public
```

Some checks compile against a private development source, so `pnpm build`,
`pnpm test`, `pnpm test:determinism`, `pnpm ci:verify`, and everything for
`gamecarry-ops` work only for the maintainers.

[The development guide](docs/DEVELOPMENT.md) has the full setup and a tour of
each package.

## Project layout

- `apps/`: the command-line tool, desktop app, mobile app, and web page.
- `packages/`: shared libraries for the bundle format, the engine, the Minecraft
  Bedrock rules, and storage.
- `docs/`: [the index](docs/README.md), the design decisions, and
  [the threat model](docs/threat-model/THREAT_MODEL.md).
- `tools/`: scripts for the checks.

The tests use made-up data. The repository contains no real worlds.

## Security

Do not report a security problem in a public issue. Use GitHub private
vulnerability reporting, as [SECURITY.md](SECURITY.md) describes.

## Contributing

Issues, documentation feedback, and design ideas are welcome. See
[CONTRIBUTING.md](CONTRIBUTING.md).

## License

Copyright (C) 2026 GameCarry contributors.

GameCarry is free software under the GNU General Public License, version 3 only
(`GPL-3.0-only`). The full text is in [LICENSE](LICENSE). GameCarry comes with
no warranty.

Third-party code keeps its own license. See
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Trademarks

GameCarry is NOT AN OFFICIAL MINECRAFT PRODUCT. It is NOT APPROVED BY OR
ASSOCIATED WITH MOJANG OR MICROSOFT.

Minecraft is a trademark of the Microsoft group of companies. Other product
names are the property of their owners. GameCarry contains no Minecraft code,
art, or game files.
