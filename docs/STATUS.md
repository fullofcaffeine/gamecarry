# Project status

GameCarry is in early development. You cannot back up or restore a world with it
yet, and there is no download. This page says what exists, what is being built,
and what comes later.

## Works today

Automated tests cover each item in this table. No item is a finished product for
players.

| Part                                  | What it does today                                                                                                                                                                                                                                                                |
| ------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Bundle format (`.gpb`)                | A ZIP archive with your files and a manifest. The manifest lists each file with its size and SHA-256 fingerprint. See [the format](BUNDLE_FORMAT.md).                                                                                                                             |
| Bundle writer                         | Creates a closed bundle from a list of files without loading large files into memory. See [creation](BUNDLE_CREATION.md).                                                                                                                                                         |
| Backup of one world folder            | Reads a world folder that you select, writes the bundle, checks it, and only then gives it its final name. The code is a library with tests on made-up worlds. No command or button starts it yet. See [the complete backup](BUNDLE_CREATION.md#the-complete-backup).             |
| Extraction into a new folder          | Checks a bundle and writes its files into a folder that did not exist before. It does not replace a file, and it is not a restore into a game. The code is a library with tests on made-up files. No command or button starts it yet. See [the extraction](BUNDLE_EXTRACTION.md). |
| Bundle inspection and verification    | Reads a bundle safely, checks every byte, and writes a receipt. See [inspection](BUNDLE_INSPECTION.md) and [verification](BUNDLE_VERIFICATION.md).                                                                                                                                |
| Local storage                         | Stores a finished bundle in a folder that you select. It does not replace an existing file. See [the Node adapter](../packages/platform-node/README.md).                                                                                                                          |
| Plugin format                         | Describes a game in a JSON file that cannot run code. A strict checker refuses unsafe or unknown content, and a test kit tries a plugin against made-up files. You cannot install a plugin yet. See [plugins](PLUGIN_MANIFEST.md).                                                |
| Minecraft Bedrock rules for Windows   | Describes where a current Bedrock installation keeps its data, and sorts files into worlds, packs, and data that must not be copied. Tests use made-up data, not a real game.                                                                                                     |
| Desktop app (run from source)         | Lets you select one `.gpb` file and check it. The check runs in a separate process. The window cannot read your files directly. See [the desktop app](../apps/desktop/README.md).                                                                                                 |
| Command-line tool (`gamecarry`)       | Has three commands: `version`, `doctor`, and `operationEvent`. It has no backup, verify, or restore command yet. See [the CLI](../apps/cli/README.md).                                                                                                                            |
| Mobile app and web page (from source) | Early screens only. They contain no finished backup, import, or restore flow.                                                                                                                                                                                                     |

## How the four rules stand in the code

The README gives four rules. This section says how much of each rule the code
obeys today.

### A backup that you can trust

After a bundle is closed, a second reader opens it again. This reader reads
every byte of every file. It compares each size and each SHA-256 fingerprint
with the manifest inside the bundle.

The result is a separate receipt that says `verified` or `invalid`, with a
reason. A look at the file list is named inspection, and GameCarry does not
report it as verification. This check works today in the libraries and in the
desktop app.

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

The check that Minecraft is closed before a backup starts is designed. It is not
connected to a real installation yet.

### No account

Each part in the table above runs locally and needs no account. A cloud storage
service is planned as an option. It is not available.

## Being built now

A command-line tool is the first release.

- **On Windows**, it will back up, verify, and restore a world of an installed
  Minecraft: Bedrock Edition game.
- **On a Mac**, it will not look for an installed game. It will work with a
  world folder that you copied to the Mac, and with bundles: check a bundle,
  keep it, and extract it.

Restore on Windows will be called complete only after a test on a real
installation succeeds.

## Later

1. **More games.** A second game that keeps its saves in files, and plugins that
   you can install. The second game is not chosen yet.
2. **Android import and export assistant.** Android does not let one app read
   the private files of another app. So GameCarry cannot scan Minecraft on a
   phone or tablet. It will open a bundle that you select and hand a standard
   Minecraft file to Android. You then confirm the import in Minecraft.
3. **iOS.** Possible later, with the same limits as Android.
4. **Optional cloud storage.** Local use will stay complete without it.

No dates are fixed.

The
[Minecraft Bedrock capability matrix](minecraft/BEDROCK_CAPABILITY_MATRIX.md)
gives the limits for each platform and the evidence for each limit.
