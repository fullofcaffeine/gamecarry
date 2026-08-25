# Minecraft Bedrock discovery

This package owns GameCarry's rules for locating a current Minecraft Bedrock
installation on Windows. The rules are game-specific, so they do not belong in
the generic plugin engine or in Cafetera.

## What it does

The package creates one read-only discovery plan. The plan asks the trusted host
to resolve Windows' `roamingAppData` known folder and bind below its
`Minecraft Bedrock` child. It then observes only this bounded family:

```text
users/**
```

The expected current root has this relative shape:

```text
Minecraft Bedrock/users/<profile>/games/com.mojang
```

`<profile>` can be `shared` or another user directory. GameCarry does not assume
that `shared` is the only valid suffix.

The plan does not contain `%APPDATA%`, a drive letter, a username, or an
absolute path. Windows can relocate the roaming profile, and the host resolves
that location at run time. The durable plan remains unchanged.

## What each result means

- `Located` means one exact directory matched the documented current shape.
- `Missing` means a complete observation contained no candidate.
- `Relocated` means a `com.mojang` directory was visible, but it had a different
  shape. GameCarry reports it and does not guess.
- `Ambiguous` means more than one possible root was visible.
- `Inaccessible` means the host could not read the bounded subtree.
- `Uncertain` means the host cannot prove that its read completed.
- `Rejected` means the canonical observation did not match the exact plan or
  contract.

Candidate IDs are hashes of relative path evidence. They are not paths and do
not grant filesystem access.

## Why this does not scan a real machine yet

The package only creates a plan and interprets canonical evidence. It has no
Node, Electron, Rust, Windows, or filesystem API.

Live tree access stays disabled until `gc-d5s.2.3` proves native
descriptor-relative containment. We do not add a temporary path-based scanner.
Tests use virtual directory facts and need neither Windows nor Minecraft.

The generic host adapter will eventually run this plan. The product package will
continue to own only the Minecraft path shape and the meaning of the result. It
will not receive native paths, file descriptors, or ambient filesystem access.

This split lets us test the Minecraft rule now without weakening the host
security boundary. A later trusted adapter can execute the same plan after it
receives an approved one-shot capability.
