# Project status

GameCarry is in early development. There is no download. A command-line tool,
built from source, can back up one world folder, check the backup, and give the
files back in a new folder. It can also make a file for the import in Minecraft.
It was tested with made-up worlds only. It cannot restore a world into the game
yet. This page says what exists, what is being built, and what comes later.

## Works today

Automated tests cover each item in this table. No item is a finished product for
players.

| Part                                  | What it does today                                                                                                                                                                                                                                                                                              |
| ------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Bundle format (`.gpb`)                | A ZIP archive with your files and a manifest. The manifest lists each file with its size and SHA-256 fingerprint. See [the format](BUNDLE_FORMAT.md).                                                                                                                                                           |
| Bundle writer                         | Creates a closed bundle from a list of files without loading large files into memory. See [creation](BUNDLE_CREATION.md).                                                                                                                                                                                       |
| Backup of one world folder            | Reads a world folder that you select, writes the bundle, checks it, and only then gives it its final name. The command `gamecarry backup` starts it. Tests use made-up worlds. See [the complete backup](BUNDLE_CREATION.md#the-complete-backup).                                                               |
| Extraction into a new folder          | Checks a bundle and writes its files into a folder that did not exist before. It does not replace a file, and it is not a restore into a game. The command `gamecarry extract` starts it. Tests use made-up files. See [the extraction](BUNDLE_EXTRACTION.md).                                                  |
| File for the import in Minecraft      | Makes one `.mcworld` file from a checked backup of one world, and reads the new file again. GameCarry does not import it. Nobody has opened such a file in a real Minecraft yet. The command `gamecarry mcworld` starts it. See [the CLI](../apps/cli/README.md#mcworld).                                       |
| Bundle inspection and verification    | Reads a bundle safely, checks every byte, and writes a receipt. See [inspection](BUNDLE_INSPECTION.md) and [verification](BUNDLE_VERIFICATION.md).                                                                                                                                                              |
| Local storage                         | Stores a finished bundle in a folder that you select. It does not replace an existing file. See [the Node adapter](../packages/platform-node/README.md).                                                                                                                                                        |
| Plugin format                         | Describes a game in a JSON file that cannot run code. A strict checker refuses unsafe or unknown content, and a test kit tries a plugin against made-up files. You cannot install a plugin yet. See [plugins](PLUGIN_MANIFEST.md).                                                                              |
| Minecraft Bedrock rules for Windows   | Describes where a current Bedrock installation keeps its data, and sorts files into worlds, packs, and data that must not be copied. Tests use made-up data, not a real game.                                                                                                                                   |
| Desktop app (run from source)         | Shows a library with the one built-in plugin, Minecraft Bedrock. Lets you select one `.gpb` file and check it. It does not make a backup. The check runs in a separate process. The window cannot read your files directly. See [the desktop app](../apps/desktop/README.md).                                   |
| Command-line tool (`gamecarry`)       | Backs up one world folder, and lists, checks, and extracts a bundle. It can make a `.mcworld` file from a bundle. It does not find an installed game, and it has no restore command. It was tested with made-up worlds only. See [the CLI](../apps/cli/README.md) and [how to try it](TRY_A_BACKUP.md).         |
| Mobile app and web page (from source) | Early screens only. They contain no finished backup, import, or restore flow.                                                                                                                                                                                                                                   |
| Android core (no screen yet)          | Checks a backup, makes a `.mcworld` file from it, and makes a checked backup from a `.mcworld` file. No screen starts it yet. Tests run it in Node.js with made-up worlds, and nobody ran it on a phone. It is too slow for a large world until [a native part exists](decisions/0015-byte-work-on-a-phone.md). |

## How the four rules stand in the code

The README gives four rules. This section says how much of each rule the code
obeys today.

### A backup that you can trust

After a bundle is closed, a second reader opens it again. This reader reads
every byte of every file. It compares each size and each SHA-256 fingerprint
with the manifest inside the bundle.

The result is a separate receipt that says `verified` or `invalid`, with a
reason. A look at the file list is named inspection, and GameCarry does not
report it as verification. This check works today in the command-line tool and
in the desktop app.

### Nothing replaced without your decision

When GameCarry stores a finished bundle in a local folder, it uses a filesystem
operation that fails if the name is already in use. This works today. A new
backup gets its final name only after the check succeeds. An extraction creates
a new folder and refuses a name that is in use.

The command-line design has no option that overwrites without a decision. The
restore design keeps the data that it replaces, so that a failed restore can go
back. Restore is not built yet.

### No half-copied world

The bundle writer calculates the size and fingerprint of each file while it
copies. If a file does not match the recorded values, the writer stops and
reports `bundle.write.sourceChanged`. This works today.

The command-line tool refuses a world with a `world.lock` file, because the game
may be running. It does not look for a running game itself. That check is
designed, but it is not connected to a real installation yet.

### No account

Each part in the table above runs locally and needs no account. A cloud storage
service is planned as an option. It is not available.

## Being built now

The command-line tool is the first release. Today it works with a world folder
that you name.

- **On Windows**, it will also find the worlds of an installed Minecraft:
  Bedrock Edition game and restore them.
- **On a Mac**, it will not look for an installed game. It works with a world
  folder that you copied to the Mac, and with bundles.

Restore on Windows will be called complete only after a test on a real
installation succeeds.

## Later

1. **More games.** A second game that keeps its saves in files, and plugins that
   you can install. The second game is not chosen yet.
2. **Snapshots of your part of a game.** One backup with your saves, settings,
   and own add-ons, and a list of what is not included. It will never contain
   the game itself, bought content, or login data. Screen and graphics settings
   will stay behind by default when you restore on a different computer. This
   work starts after the restore of one world into Minecraft works. See
   [the decision](decisions/0014-snapshot-of-the-players-part.md).
3. **Android import and export assistant.** Android does not let one app read
   the private files of another app. So GameCarry cannot scan Minecraft on a
   phone or tablet. It will open a bundle that you select and hand a standard
   Minecraft file to Android. You then confirm the import in Minecraft.
4. **iOS.** Possible later, with the same limits as Android.
5. **Optional cloud storage.** Local use will stay complete without it.

No dates are fixed.

The
[Minecraft Bedrock capability matrix](minecraft/BEDROCK_CAPABILITY_MATRIX.md)
gives the limits for each platform and the evidence for each limit.
