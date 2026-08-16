# Contained tree helper

This private package is the disabled native executable for strict directory
inspection. It is GameCarry-local while the design is tested. Its protocol and
containment rules stay product-neutral so a later extraction can be mechanical.

## Why Haxe and Rust

The helper parses untrusted filesystem state and binary messages outside the
JavaScript process. Its source is Haxe. The pinned haxe.rust compiler generates
the native Rust program. This keeps the protocol types close to GameCarry's
portable Haxe core while Rust provides memory-safe native code and direct
operating-system APIs without a garbage-collected runtime.

The build uses haxe.rust's Metal profile. It forbids unsafe Rust, does not link
the Haxe compatibility runtime, and formats the generated Rust before the Rust
compiler checks it. The generated source is a review surface, but it is not an
authored file. Fix behavior in Haxe or in a reusable haxe.rust boundary.

The repository pins haxe.rust, Rust, and Cargo in `config/toolchain.json` and
the Lix descriptor. `rust-toolchain.toml` helps installations that use Rustup.
The build script also checks the exact Rust compiler commits because a system or
Homebrew Cargo executable does not enforce a Rustup override. `Cargo.lock` is
committed, and every build uses `cargo build --locked`.

## Current behavior

The executable has no filesystem authority. It accepts no command-line
arguments. It writes the fixed protocol `Hello(0)` frame to standard output and
then waits for the client to close standard input. Any input fails with one
constant diagnostic because native root binding and filesystem operations do not
yet exist.

The package exports a fixed Node host at `@gamecarry/native-tree-helper/host`.
The host selects this package's binary. Callers cannot provide another
executable, arguments, a working directory, or an environment. Its result
exposes only `write`, `closeInput`, and `terminate`. It never exposes the child
process, PID, executable path, or stderr text.

The portable Haxe package owns the complete version-one payload codec for
enumeration, exact-read, observed-digest, and closed-outcome messages. The
powerless native helper does not duplicate that codec yet. Its generated Rust
implements only the fixed greeting that it can honestly use before any native
operation is admitted.

The generated Rust greeting and the Haxe engine codec use the same known-answer
frame:

```text
Haxe: Hello(0), empty payload
wire: 43535452010001000000000000000000
generated Rust: Hello(0), empty payload
```

The process test also checks the empty helper greeting recorded in
`test/fixtures/protocol-v1.json`.

This package does not make a containment profile supported. A later slice must
add the Haxe read-session facade, private native root inheritance, strict
handle-relative operations, runtime probes, and the APFS attack corpus before
GameCarry can read a plugin-selected tree.
