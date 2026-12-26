# ADR 0014: A snapshot is the player's part of one game

- **Status:** Accepted
- **Date:** 2026-12-26
- **Decision owner:** GameCarry owner
- **Tracked by:** `gc-0k5`

This record sets a direction. **Nothing in it is built yet.** The
[status page](../STATUS.md) says what works today.

## Context

GameCarry started with worlds from Minecraft: Bedrock Edition. But a player
makes more than a world. Settings and add-ons are also work that the player does
not want to lose. The player wants to continue on another computer without a
copy of the complete game.

A copy of everything is not a good answer. The store installs the game. Bought
content has a license. Login data must stay private. A graphics setting from one
computer can make the game start badly on another computer.

The bundle format can already describe most of this. A manifest has a list of
artifacts. Each artifact has a kind and a portability class. The field
`backupMode` says if a bundle is `complete` or `selected`. But the backup
planner accepts only one artifact for each bundle today.

## Decision

A **snapshot** is one bundle that holds the player's part of one game: saves,
settings, and the player's own add-ons. It also lists what is not included.

### What a snapshot holds

| Item                                                               | In the snapshot            | Restore on a different computer      |
| ------------------------------------------------------------------ | -------------------------- | ------------------------------------ |
| Saves and worlds                                                   | Yes                        | Yes, if the game and its version fit |
| The player's own add-ons in the game's data folder                 | Yes                        | Yes, if the game and its version fit |
| Gameplay settings, such as key bindings, language, and sound       | Yes                        | Only if the player selects them      |
| Device settings, such as resolution, graphics, and folder paths    | Yes                        | Not by default                       |
| One settings file that mixes gameplay settings and device settings | Yes, the complete file     | Not by default                       |
| Bought add-ons, and mods in the folder of the installed game       | No, only named in the list | The player installs them again       |
| The game program and its content                                   | Never                      | The store installs it                |
| Caches, logs, and lock files                                       | Never                      | Not applicable                       |
| Login data, account data, and anti-cheat files                     | Never                      | Not applicable                       |
| Settings in the Windows registry                                   | Not supported              | Not applicable                       |

A plugin must name each file that a snapshot holds. GameCarry reports an unknown
file and does not copy it silently. If a file can hold login data, GameCarry
does not copy it. For this reason, the Bedrock rules still refuse the
`minecraftpe` folder, and its settings are not part of a snapshot.

### Rules

1. **No new bundle type.** A snapshot is a bundle with `backupMode: complete`. A
   bundle with only a part that the player selected says `selected`. No text
   calls that part a complete snapshot.
2. **One pass, with the game closed.** GameCarry reads all files of a snapshot
   in one operation. It never adds files to an old bundle. A newer state is a
   new snapshot.
3. **Device settings stay behind by default.** A plugin gives them the
   portability class `sameInstallation`. A mixed file gets this class too.
4. **Restore works for each item.** The player sees a plan first. GameCarry
   never merges two saves and never replaces a save without the player's
   decision. Before a replacement, it keeps the data that it replaces.
5. **Restore of one world comes first.** No work on snapshots starts before
   GameCarry can restore one world into Minecraft on Windows, with a test on a
   real installation.

### Order of the work

1. Restore one world into the game on Windows.
2. Add a settings rule to the made-up example plugin.
3. Put more than one artifact into one bundle.
4. Test a made-up game that has a save and a settings file.
5. Add a second game: backup, check, and extraction.
6. Add restore with the defaults from this record.

### Words

Do not say that GameCarry makes a game portable or copies a whole game. The new
computer still needs the game, a version that fits, and the player's account.
Public text says "planned" until the feature works.

## Consequences

- The list of missing items is text at first. A restore check needs a typed list
  of requirements, because a program must not read a decision from a text. The
  restore work adds that list to the manifest.
- An exclusion cannot name its root folder today. A game with two root folders
  needs that field first.
- A snapshot does not change the cloud copy of a store. The store can replace a
  restored file at the next start of the game. The restore plan must warn about
  this if the plugin knows it.
- For some games, a snapshot is not complete for the player: the settings can be
  in the registry, or a save can work with one account only.

## Alternatives considered

### Worlds and saves only

Rejected. The player loses settings and add-ons that no store keeps.

### Copy the complete game folder

Rejected. It copies licensed content and login data, and it does not give the
player the right to start the game.

### Leave device settings out of the backup

Rejected. They are useful for a restore on the same computer.

### Remove the device settings from a mixed file

Not now. It needs reviewed rules for each file format. The complete file stays
in the bundle, so later work can still do this.

### A separate snapshot type

Rejected. It would repeat the bundle manifest.
