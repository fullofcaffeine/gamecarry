# Genes development tooling pin

GameCarry uses `@genes-ts/tooling` to run a safe development build session.
Genes owns HXML inventory, file watching, compiler reuse, candidate staging,
last-good publication, and crash recovery. GameCarry owns strict TypeScript
validation, Vite, React refresh policy, terminal output, and process signals.

The package is not published in the npm registry yet. This directory therefore
contains one prebuilt npm archive from the exact reviewed Genes commit in
`source.lock.json`. Two independent `npm pack` runs produced the same SHA-256
digest before this archive was admitted.

The repository must verify the archive size and digest before dependency or
development commands run. A machine-local `../genes` checkout is not package
identity and is never used at runtime.

After Genes publishes an immutable package, replace this archive with the exact
published version and its release receipt. Do not keep both dependency paths.
