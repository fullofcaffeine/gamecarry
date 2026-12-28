# ADR 0015: The byte work on a phone needs a small native module

- **Status:** Proposed
- **Date:** 2026-12-27
- **Decision owner:** GameCarry owner
- **Tracked by:** no task yet

## Context

The Android application must check a backup, make a `.mcworld` file, and make a
backup from a `.mcworld` file. Each action reads each byte at least two times:
once for the SHA-256 of the complete file, and once for the content of each
entry. This work needs SHA-256, CRC-32, and inflate, the reader of the DEFLATE
compression.

React Native runs JavaScript in Hermes. Hermes interprets byte code and has no
JIT compiler, so a loop over bytes is much slower than in Node.js. A world of
200 MB is realistic, and it must not need many minutes.

There are three candidates:

- **(a)** Haxe code only.
- **(b)** Small JavaScript libraries: `fflate` 0.8.3 and `@noble/hashes` 2.2.0.
- **(c)** A small Expo module that calls `MessageDigest`, `Inflater`, and
  `CRC32` of Android.

## Measurements

All values are MB per second. Larger is better. The computer was an Apple M2 Pro
with much other work, so the real values are higher. Compare the columns, and do
not read a value as a limit.

| Work                               | Hermes    | Node.js without JIT | Node.js | Java 17   |
| ---------------------------------- | --------- | ------------------- | ------- | --------- |
| SHA-256, `haxe.crypto`             | 0.2       | 0.4                 | 3.6     |           |
| SHA-256, our Haxe code             | 0.3 – 0.4 | 0.6                 | 11      |           |
| SHA-256, `@noble/hashes`           | 0.2       | 0.2                 | 28      |           |
| SHA-256, `MessageDigest`           |           |                     |         | 25 – 32   |
| CRC-32, our Haxe code              | 1.7 – 3.4 | 2.7                 | 44      |           |
| CRC-32, `java.util.zip`            |           |                     |         | above 600 |
| Inflate of text, `haxe.zip`        | 0.8       | 1.4                 | 24      |           |
| Inflate of text, `fflate`          | 1.7       | 2.9                 | 11      |           |
| Inflate of text, `java.util.zip`   |           |                     |         | 99 – 138  |
| Deflate of text, `fflate`, level 1 | 0.3 – 0.7 | 0.7                 | 37      |           |

The first column is a real Hermes virtual machine, but an older one: the one of
React Native 0.79. The package of React Native 0.86 contains only the compiler
for a computer. **Nothing was measured on a phone.** The first measurements used
1 to 8 MB of made-up data.

The finished core with candidate (a) then ran the three actions one after the
other:

| Made-up world                    | Where            | Time on the clock | Processor time |
| -------------------------------- | ---------------- | ----------------- | -------------- |
| 2 MB of content                  | Hermes           | 22 s              | about 9 s      |
| 100 MB of content, file of 53 MB | Node.js with JIT | 53 s              | 15 s           |

The memory of the Node.js process did not grow with the file: its peak was less
than 10 MB above its start for 10 MB and for 100 MB of content.

From the processor time, the three actions need about 15 minutes for 200 MB in
Hermes on this computer. A phone is probably three to five times slower. That is
a guess.

## Decision

1. **Candidate (c) is the goal.** (a) and (b) are too slow for a real world on a
   phone, and the difference between them is small.
2. **The ZIP rules stay in Haxe.** `gamecarry.engine.archive` reads and writes
   the ZIP format behind small ports. A native module does only the byte work
   behind the port `ArchiveCodec`. It gets compressed bytes, and it returns a
   size, a SHA-256, a CRC-32, and the content of a small text.
3. **Until then, the core uses (a).** `HaxeArchiveCodec` has the same speed as
   the libraries in Hermes, and it adds no package. It also stops near the
   stated size of an entry, and it refuses hidden bytes after the DEFLATE data.
4. **No compression on the phone.** The compressed bytes of an entry are equal
   in a `.gpb` file and in a `.mcworld` file. So `ZipCopy` copies them. The
   program then reads the new file completely, as the desktop does. It also
   compares the digest of the sent bytes with the digest of the new file. That
   is one more SHA-256 over the new file, and it finds a changed byte in a
   header.

The application must not be released for real worlds with `HaxeArchiveCodec`.

## Consequences

- The next step is a native module. It needs its own review, because it is the
  first native code of the application. It needs no Android permission.
- The planning of a backup is still one step without a pause, and it uses
  `haxe.crypto`. With 1,000 files it stopped Hermes for 12 seconds on the busy
  computer. The digest of a text must also go through the native module, or the
  planning needs smaller steps.
- The desktop continues to use its Node.js readers. It could use the portable
  reader later, with a codec from Node.js.
- The portable code does not read or write ZIP64. A file of 4 GiB or more, or
  with more than 65,534 entries, is refused on a phone.
- Expo FileSystem has no call that forces data to the storage device. A finished
  file can be lost when the phone loses power directly after the action.

## What would change this decision

- A Hermes version that compiles byte loops to machine code.
- A measurement on a phone that shows a speed of more than 20 MB per second for
  SHA-256 without a native module.
