# ADR 0012: Read one user-selected folder through plain Node for the owner-only first release

- **Status:** Accepted
- **Date:** 2026-12-24
- **Decision owner:** GameCarry owner
- **Tracked by:** `gc-d5s.10.1`; Windows work in `gc-d5s.10.6`

## Context

The first useful GameCarry release is a command-line tool that backs up one
Minecraft Bedrock world. Only the project owner uses this release, on the
owner's own computers. Windows and macOS are both targets of this release.

Existing rules say that GameCarry must not scan the disk through ambient paths.
The [threat model](../threat-model/THREAT_MODEL.md) and
[ADR 0005](0005-declarative-plugin-boundary.md) require host-issued handles and
proven containment before a plugin can read game data. That containment is not
built yet. The Node platform reports `recursiveContainmentNotProven`, and plugin
binding returns `HostUnsupported`.

Waiting for full containment on both systems would delay the first real backup,
and the main risk it controls does not exist yet. No downloaded plugin chooses
the folder. The owner chooses it.

## Decision

For the owner-only first release, GameCarry may read **one folder that the user
explicitly selected** with ordinary Node filesystem calls.
`SelectedFolderReader` in `packages/platform-node` is the only code that uses
this exception.

The exception has these limits:

1. **One explicit folder.** The caller passes one absolute path that the user
   typed or selected. The reader does not search for games, expand patterns,
   read a default location, or accept a path from a plugin or a bundle.
2. **Read only.** The reader lists, opens for reading, and reads. It does not
   create, change, rename, or delete anything in the selected folder. Reading
   can still cause the operating system to update access times.
3. **No links, no special entries.** The selected folder and every entry below
   it must be a plain file or a plain directory. A symbolic link, a Windows
   junction that Node reports as a link, a device, a pipe, a socket, or a file
   with more than one hard link is a typed refusal. The reader never follows a
   link.
4. **Nothing is skipped.** Every entry is in the result or causes one typed
   refusal. This includes unreadable entries and names that are not valid
   Unicode, not canonical NFC, or not portable.
5. **A changed folder is a failure.** The reader compares file identity, size,
   and times before and after it hashes each file. It then checks every listing
   and every entry again. A difference fails the whole read and tells the user
   to close Minecraft.
6. **Explicit limits.** Entry count, depth, path length, single-file bytes,
   total bytes, and returned text are bounded.
7. **No host paths in results.** Observations and problems contain only paths
   relative to the selected folder.

## What this decision does not do

- It does not implement or replace the plugin containment boundary.
- It does not change a containment report. `CurrentPlatformContainmentReports`
  still reports `recursiveContainmentNotProven`, and plugin binding still
  returns `HostUnsupported`.
- It does not let a plugin, a bundle, or generated content select a path.
- It does not allow any write outside the existing storage adapters.
  [ADR 0013](0013-extract-into-a-new-folder.md) is the separate decision for an
  extraction into a new folder.

## Known gaps

Node has no call that opens a file relative to an open directory handle.
Therefore the reader checks an entry by path and then opens it by path. A
program that runs as the same user can replace a parent directory between these
two steps. The identity checks and the final pass detect a replacement that is
still in place, but they cannot prove that none happened for a moment.

A file can be streamed a second time for the backup writer. That second stream
is tied to the first observation by file identity, size, and times only. The
reader does not hash the bytes again. The byte proof is the backup writer's own
check: `NodeBundleWriter` hashes the streamed bytes and fails with
`sourceChanged` when the SHA-256 differs from the planned digest.

On Windows, Node has no `O_NOFOLLOW`. There the reader depends on the check
before the open and on the comparison of the opened handle with that check. Node
reports junctions and symbolic links as links. It does not report every other
reparse point, such as a cloud-storage placeholder.

The hosted Windows job runs the reader and storage tests on Windows Server. It
covers symbolic links, junctions, a file that Windows permissions make
unreadable, a file that another program locks, and a file that another program
replaces between the check and the open. The reader refuses a disk that gives no
usable file number. These cases have no Windows evidence yet:

- a real Minecraft installation, and a world that the game has open;
- other reparse points, such as a cloud-storage placeholder;
- device files, network folders, and FAT or exFAT disks;
- alternate data streams, which are extra data that NTFS can attach to a file:
  the reader does not see them, so a backup does not contain them;
- a disk that is mounted as a folder. The reader refuses an entry on another
  disk, but no test mounts one, because a failed cleanup could delete its files.

The remaining gaps are acceptable only while the owner selects the owner's own
folder on the owner's own computer.

## Removal condition

This exception ends before any person other than the owner uses GameCarry. At
that point one of these must be true:

- the contained native tree helper reads the selected folder through
  handle-relative calls, and its conformance evidence covers Windows; or
- a new ADR accepts a different, reviewed boundary.

When that happens, replace `SelectedFolderReader` or put it behind the contained
session, and mark this ADR **Superseded**.

## Alternatives considered

### Wait for the contained native helper

Rejected for now. It blocks the first real backup on work whose main purpose is
to contain untrusted plugins, and the first release has none.

### Mark the Node containment profile as satisfied

Rejected. The claim would be false, and it would let plugin binding proceed
without the proof that the profile requires.

### Scan the usual Minecraft location automatically

Rejected. That is the ambient scanner that existing rules forbid. The user must
select the folder.
