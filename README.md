<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/brand/gamecarry-wordmark-dark.svg">
    <img src="assets/brand/gamecarry-wordmark-light.svg" alt="GameCarry logo: a carry case with a window that shows hills, a path, and a sun, next to the name GameCarry" width="360">
  </picture>
</p>

# GameCarry

**Carry the world. Keep the proof.**

Years of play live in one folder, on one device. One dead disk or one lost
tablet can take all of it. GameCarry is being built to copy your game worlds and
saves, prove that the copy is complete, and put them back when you need them.

It is made for many games. Each game is added with a plugin, and Minecraft:
Bedrock Edition is the first.

> **Status: early development.** There is no download, and you cannot back up or
> restore a world with GameCarry yet. See [Where it stands](#where-it-stands).

<p align="center">
  <img src="assets/screenshots/desktop-verify.gif" alt="Animation of the GameCarry desktop app. A person selects a sample backup and presses the button Verify selected backup. The app shows its progress and then the text Backup verified with a receipt number. The person selects a damaged copy and checks it. The app shows the text Backup is not valid." width="800">
</p>

This is the desktop app, run from source, with two sample backups. It reads
every byte of the first backup and reports "Backup verified". The second backup
is a copy with one changed byte, and the app reports "Backup is not valid". The
sample holds made-up data, not a game world.

## Four rules

GameCarry is built on four rules. The finished parts obey them today, and
[the status page](docs/STATUS.md) shows which parts those are.

**A backup that you can trust.** GameCarry reads the finished backup again, byte
by byte, before it says "verified". You know that the copy is good before the
day you need it.

<p align="center">
  <img src="assets/screenshots/desktop-check-verified.png" alt="The Backup check card of the desktop app after a check of the intact sample. A green panel shows a check mark, the text Backup verified, and a receipt number." width="640">
  <br>
  <img src="assets/screenshots/desktop-check-damaged.png" alt="The same card after a check of the damaged copy. An orange panel shows an exclamation mark, the text Backup is not valid, and a receipt number." width="640">
</p>

These are the two results on the screen. The app does not show the reason for a
refusal yet. The receipt file that it writes next to the backup has the reason,
here `bundle.verification.digest-mismatch`.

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

A few games need more than a description. For those, reviewed code ships inside
GameCarry. Minecraft uses both.

**Today,** the plugin format, its checker, and a test kit with made-up games
exist. You cannot install a plugin yet, and Minecraft is the only real game in
progress. A second game is planned, to prove that the design is not tied to
Minecraft. Read [how plugins work](docs/PLUGIN_MANIFEST.md) and see
[an example](packages/contracts-hx/examples/plugins/minimal-synthetic.json).

## Where it stands

- **Works today.** The backup file format (`.gpb`, a "bundle") and the code that
  writes a bundle, checks every byte, and stores it without replacing a file. A
  desktop app, run from source, checks a bundle that exists. Automated tests
  cover these parts.
- **Being built now.** A command-line tool. On Windows, it will back up, verify,
  and restore a world of an installed game. On a Mac, it will work with a world
  folder that you copied there, and with bundles: check, keep, and extract.
- **Later.** Plugins that you can install, and a second game. An Android
  assistant that hands a world file to Minecraft, because Android does not let
  one app read the files of another app. Possibly iOS. An optional cloud storage
  service; local use will not depend on it.

[The status page](docs/STATUS.md) has the details and the limits for each
platform.

## Build and test

GameCarry is a [pnpm](https://pnpm.io) workspace. Most code is written in
[Haxe](https://haxe.org) and compiled to strict TypeScript. You need Node
22.22.0 and pnpm 10.13.1.

```sh
corepack enable
pnpm install --frozen-lockfile
pnpm ci:verify       # all checks, slow
pnpm dev:desktop     # start the desktop app
```

<!-- PRIVATE-DEPENDENCIES-NOTE: remove this block when the dependencies are public. -->

> **Current limit.** Two Haxe dependencies, `electron-hx` and `react-native-hx`,
> are in private repositories at the moment. `pnpm install` downloads them, so
> it stops for a person who has no access. `pnpm test` and `pnpm ci:verify` also
> need a private development dependency. You can read all of the code, but you
> cannot build all of it yet.

<!-- END PRIVATE-DEPENDENCIES-NOTE -->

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
