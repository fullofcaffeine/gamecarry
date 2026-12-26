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
   with an exclusive create. It never opens an existing file for writing. The
   only entry that it can replace is an empty folder that it created itself.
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

- On a disk that replaces an empty folder, GameCarry replaces only its reserved
  folder. Another program can remove that folder and create its own empty folder
  between the two calls. Then the rename replaces the empty folder. macOS and
  Linux refuse a file at this place. For a current Windows, this is not
  confirmed.
- On a disk with the older Windows rule, GameCarry must rename without a
  reserved name. The disk refuses a folder. But it can replace a **file** that
  another program creates with the same name between the two calls. That file is
  lost. Node 22 has no call that prevents this.
- GameCarry finds the older rule with a test rename of an empty folder. If
  another program holds that new empty folder at this moment, GameCarry can take
  a current disk for an older one. Then the first point applies without the
  reserved folder.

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

Rejected as the normal way. A rename can replace an empty folder that another
program created. An earlier version did this on Windows, because the documents
of Microsoft say that `MoveFileExW` refuses an existing folder. Node 22.22.0
calls exactly that function through libuv 1.51.0. The test on Windows Server
2025 showed that the function replaces an empty folder there.

### Select the steps by the name of the system

Rejected. The rule depends on the Windows version and possibly on the file
system. A test rename on the same disk gives the answer.

### Create the empty folders of the source

Rejected for now. The manifest gives only a text for the reason, and a program
must not read a decision from a text. A typed field in a later manifest version
can change this.
