# Extracting a bundle into a new folder

GameCarry can write the files of one verified bundle into one new folder.

This is not a restore. The operation does not look for a game, does not know a
game, and does not change a game folder on its own. The caller selects the
destination. The command [`gamecarry extract`](../apps/cli/README.md#extract)
starts the operation.

The code is `BundleExtraction` in `packages/platform-node`. Its tests use
invented files.

## The practical problem

A bundle is a file that anybody can make. Its names and bytes can be hostile or
damaged. The destination is a normal folder, where other programs also work.

So an extraction must not:

- write outside the new folder, through a path or through a link;
- write into a folder that exists, or replace a file;
- use a bundle that changed after the check; or
- leave a half-written folder that looks complete.

## The steps

1. **Prepare.** Check the name, the destination, and the cancellation request.
   Nothing may have the wanted name, not even an empty folder.
2. **Inspect.** Read the manifest. Refuse an unsafe path, two names that meet,
   and a bundle above the limits, before the long read.
3. **Verify.** `BundleVerifier` reads every byte and publishes its receipt in
   the storage folder.
4. **Reopen.** Open the bundle once more. The digest of the complete opened file
   must be the digest in the receipt.
5. **Create the folders.** Create `.gamecarry-<random>-<name>.extracting` in the
   destination, and the folders of the bundle below it.
6. **Write the files.** Read each file from the handle of step 4. Compare its
   size and SHA-256 with the manifest during the write.
7. **Make visible.** Check that the temporary folder has the written entries and
   no other. Then give it the wanted name.

### Why the bytes come from the verified bundle

A file can be replaced between a check and a later read. The receipt has the
SHA-256 of the complete verified file. Step 4 calculates it again for the opened
file, and step 6 reads from the same handle. So another file stops the
extraction before a folder exists. If the same file changes after step 4, its
bytes do not match the manifest, and the extraction stops.

The extraction uses the ZIP reader of the verification. There is no second one.

### Why a temporary folder and a rename

A folder cannot appear with all its files in one step. A rename can show it in
one step, because the temporary folder is on the same disk.

A rename must not replace the entry of another program. But Node has no rename
that refuses every used name, and the disks differ:

| Disk                                           | Empty folder with the name | Folder with content | File            |
| ---------------------------------------------- | -------------------------- | ------------------- | --------------- |
| macOS, Linux                                   | Replaced without a message | Refused             | Refused         |
| Current Windows (seen on Windows Server 2025)  | Replaced without a message | Not confirmed       | Not confirmed   |
| Older Windows rule, from Microsoft's documents | Refused                    | Refused             | Can be replaced |

The platform tests write the rules of their disk to the log. The name of the
system does not say which rule a disk has. So GameCarry uses one order of steps
everywhere:

1. Create the wanted name with `mkdir`. This fails for every existing entry,
   also for an empty folder. The name is now reserved.
2. Check that the reserved folder is still the created one, and empty.
3. Rename the temporary folder over the reserved folder. On most disks, the
   extraction is complete here.
4. If the system refuses the rename, check the reserved folder again. An entry
   of another program ends the extraction now, as `nameTaken`.
5. Create a new empty folder in the temporary folder, and rename it over the
   reserved folder. This shows which rule the disk has.
   - The disk replaces it: a program holds a file for a moment. This often is a
     virus scanner. The new folder is the reserved one now. Go to step 2 after
     100 milliseconds.
   - The disk refuses it: remove both empty folders with `rmdir`, and rename the
     temporary folder directly.

GameCarry tries up to 30 times, which is about three seconds. It checks the name
before each try. So a used name ends the wait, and a retry does not replace the
folder of another program. The tests play the older rule, because the hosted
Windows does not use it.

Each file and folder is synced before the rename, and the destination after it.
A power loss should not show the wanted name without its files. How much a sync
protects depends on the filesystem and the disk.

## What remains after a stop

The result of a stopped extraction has the step, the cause, and `remains`:

| Stopped in                       | `temporaryFolder`          | `newFolder`   |
| -------------------------------- | -------------------------- | ------------- |
| Prepare, inspect, verify, reopen | `null`                     | `none`        |
| Create the folders, write        | `null`, or the kept folder | `none`        |
| Make visible, before the rename  | `null`, or the kept folder | `none`        |
| The same, and a clean-up failed  | `null`, or the kept folder | `reserved`    |
| Make visible, after the rename   | `null`                     | `unconfirmed` |

GameCarry deletes the temporary folder, because the bundle still has every file.
It deletes only the files and folders that it created. It compares the file
number of each entry first, and it has no recursive delete. If another program
changed the temporary folder, GameCarry stops the clean-up and returns the name
of the folder.

`reserved` means that the wanted name is a folder that this attempt created, and
that it could not be removed. Another program can have put an entry in it.
`unconfirmed` means that every file is there, but the last check or sync failed.

From step 3 on, the receipt of the verification stays in the storage folder.

If the process ends without a result, the destination shows how far it came:

- Only a `.gamecarry-….extracting` folder: the extraction is not complete.
- That folder and an empty folder with the wanted name: the process ended
  between the two last calls.
- Only the wanted name: the files are complete.

GameCarry does not clean up after an ended process yet. The name starts with a
dot, so macOS hides the folder.

## Which part refuses what

| Threat                                                    | First refusal                                    | Second rule                |
| --------------------------------------------------------- | ------------------------------------------------ | -------------------------- |
| `../`, absolute path, drive letter, UNC, backslash        | Manifest codec, before a folder exists           | `BundleExtractionPlanner`  |
| `NUL`, `a:b`, a dot or a space at the end                 | Manifest codec                                   | `BundleExtractionPlanner`  |
| A name that is not in the Unicode form NFC                | Manifest codec                                   | `BundleExtractionPlanner`  |
| The same attacks in the names inside the ZIP              | ZIP reader and `BundleInspector`                 | No ZIP name becomes a path |
| `Save/a` and `save/b`, or `a.dat` and `A.dat`             | `BundleExtractionPlanner`                        | Exclusive create           |
| A file and a folder with one name                         | `BundleExtractionPlanner`                        | Exclusive create           |
| Names that only this disk treats as one, like `σ` and `ς` | Exclusive create                                 | None                       |
| A link or a junction in the temporary folder              | Check of the folder chain around each create     | Final check                |
| The wanted name appears during the extraction             | `mkdir`, and a check before each rename          | None                       |
| A damaged bundle                                          | `BundleVerifier`, with an `invalid` receipt      | Digest of each file        |
| A replaced bundle                                         | Digest of the reopened file                      | Digest of each file        |
| Too many entries or bytes                                 | ZIP reader, codec, and `BundleExtractionPlanner` | Planned size of each file  |
| An entry that expands past its declared size              | ZIP reader, during the verification              | Planned size of each file  |

## What the result does not have

- **Empty folders.** The manifest lists a folder without files as an exclusion.
  It does not say in a typed field that the entry is a folder. A guess from the
  text could create a folder where a file was. So GameCarry does not create it.
  The result returns every exclusion of the manifest.
- **File times and permissions.** Each file gets the time of the extraction. On
  macOS and Linux, only the current user can read it.
- **More than one item.** A bundle with two artifacts, or with a portable copy,
  is refused. GameCarry does not make such a bundle from a folder today.

## Limits

The caller gives the limits. `BundleExtractionPlanner.defaultLimits()` allows
100,000 files and folders, 4 GiB for one file, and 64 GiB in total. These are
the limits of the folder reader.

Memory holds the manifest, the list of created entries, and one ZIP chunk. The
bundle is read four times in total. The verification reads it once for the
digest of the file and once for the digest of each entry. The extraction does
the same.

Cancellation works until the last step starts. GameCarry checks it between two
chunks, and not during the creation of the folders.

[ADR 0013](decisions/0013-extract-into-a-new-folder.md) gives the remaining
limit of a write through Node paths.
