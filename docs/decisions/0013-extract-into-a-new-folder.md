# ADR 0013: Extract a verified bundle into a new folder through plain Node

- **Status:** Proposed
- **Date:** 2026-12-25
- **Decision owner:** GameCarry owner
- **Tracked by:** `gc-d5s.10.4`

## Context

[ADR 0012](0012-owner-only-selected-folder-read.md) permits one read of one
selected folder through plain Node. It does not permit a write outside the
storage adapters. The first release also needs a way to get the files of a
backup back.

The native tree helper cannot do this work. It has no filesystem operation yet,
and its protocol has messages for reading only.

## Decision

`BundleExtraction` in `packages/platform-node` may create **one new folder** in
**one destination that the user explicitly selected**.

1. **New entries only.** The operation creates folders with `mkdir` and files
   with an exclusive create. It never opens an existing file for writing. It
   replaces only an empty folder that it created itself, except in the gap that
   the next section describes.
2. **Verified content only.** The bundle passes the verifier first. The
   extraction reads from one opened file with the verified digest.
3. **No path from a plugin.** The bundle gives relative paths, and the manifest
   codec and the extraction planner check them. The destination and the name of
   the new folder come from the caller.
4. **Own entries only.** The clean-up deletes only entries that the same attempt
   created, one by one.
5. **No restore.** The operation has no rule about a game. No text says that a
   game was restored.

## Known gap

Node creates a file by its path. It has no call that creates a file below an
open folder handle. A program that runs as the same user can replace a parent
folder with a link between two calls.

GameCarry compares the complete chain of folders with their file numbers before
each create and again after it. It writes the first byte only after the second
check. This has the following effect:

- If the link is still there at the second check, the extraction stops. An empty
  file or an empty folder can stay behind the link.
- If the other program removes the link again before the second check, the check
  can miss it. GameCarry also compares the file at the expected path with the
  opened file. So this file must be in the expected folder at that moment.
- A program with the same rights can also change the files after the last check.

The last rename has a gap too. Node checks a name and renames in two calls:

- **On Windows, a file of another program can be lost.** There a rename never
  replaces a folder, so GameCarry must remove its reserved folder first. Then it
  checks the name and renames. If another program creates a **file** with
  exactly this name between the check and the rename, Windows replaces that
  file. A folder is safe: Windows refuses the rename.
- **On macOS and Linux, an empty folder can be lost.** Another program can
  remove the reserved folder and create its own empty folder after the check.
  Then the rename replaces it. A file and a folder with content are safe.

GameCarry makes the gap as small as Node permits. The check and the rename are
two synchronous calls, one directly after the other. No documented function of
`node:fs` in Node 22 closes the gap. `rename` has no option that refuses a used
name, `link` does not work for a folder, and `cp` copies in many steps.

The clean-up has the same gap. It can delete an entry behind a link only if that
entry has the file number of an entry that this attempt created. `rmdir` deletes
only an empty folder.

The check covers the destination and everything below it. A folder above the
destination can be a link, as for the storage folder.

This gap is acceptable only under the conditions of ADR 0012: the owner uses the
tool on the owner's own computer.

## Removal condition

The removal condition of ADR 0012 also applies here. Before another person uses
GameCarry, a contained helper must do the write, or a new ADR must accept a
different boundary.

## Alternatives considered

### Write into the final folder

Rejected. After a crash, a half-written folder would look like a result.

### Rename without a reserved name

Rejected. On macOS and Linux, a rename replaces an empty folder that another
program created. Node 22.22.0 does not offer the system calls that rename
without replacing.

### Keep the reserved folder and only repeat the rename

Rejected. The test on Windows Server 2025 shows that Windows refuses this rename
each time. The extraction would never end there. Node 22.22.0 uses libuv 1.51.0,
which calls `MoveFileExW` with `MOVEFILE_REPLACE_EXISTING`. Microsoft documents
that this call gives an error for an existing folder.

### Move the files one by one into the reserved folder

Rejected. This has no gap for the name. But after a crash, a folder with a part
of the files would have the final name.

### Start a Windows program that renames without replacing

Not used now. For example, `Directory.Move` in PowerShell refuses every used
name. This closes the gap without native code of GameCarry. But it needs another
program, which a computer can block, and it then needs the same direct rename as
a second way. The native helper is the better place for this call.

### Create the empty folders of the source

Rejected for now. The manifest gives only a text for the reason, and a program
must not read a decision from a text. A typed field in a later manifest version
can change this.
