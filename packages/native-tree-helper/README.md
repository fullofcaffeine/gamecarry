# Contained tree helper

This private package is the disabled native executable for strict directory
inspection. It is GameCarry-local while the design is tested. Its protocol and
containment rules stay product-neutral so a later extraction can be mechanical.

## Why Rust

The helper parses untrusted filesystem state and binary messages outside the
JavaScript process. Rust gives this small boundary memory-safe parsing and
direct operating-system APIs without a garbage-collected runtime.

The repository pins the complete Rust and Cargo release identities in
`config/toolchain.json`. `rust-toolchain.toml` helps installations that use
Rustup. The build script also checks the exact compiler commits because a system
or Homebrew Cargo executable does not enforce a Rustup override. `Cargo.lock` is
committed, and every build uses `cargo build --locked`.

## Current behavior

The executable has no filesystem authority. It accepts no command-line
arguments. It writes the fixed protocol `Hello(0)` frame to standard output and
then waits for the client to close standard input. Any input fails with one
constant diagnostic because payload codecs and native root binding do not yet
exist.

The Rust codec and the Haxe engine codec use the same known-answer frame:

```text
Haxe: Hello(0), payload 01 02
wire: 435354520100010002000000000000000102
Rust: Hello(0), payload 01 02
```

The process test also checks the empty helper greeting recorded in
`test/fixtures/protocol-v1.json`.

This package does not make a containment profile supported. A later slice must
add closed payload codecs, a fixed-executable Node transport, native root
binding, runtime probes, and the APFS attack corpus before GameCarry can read a
plugin-selected tree.
