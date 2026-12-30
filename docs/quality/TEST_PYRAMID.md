# Test trophy and platform conformance

This document assigns each important GameCarry risk to a proof layer. It is a
map of **what must be demonstrated**, not a claim that every future platform
lane already exists.

The short rule is:

> Use the cheapest deterministic test that can prove the behavior, then add the
> narrowest real-platform test needed to cover what simulation cannot prove.

## The GameCarry test trophy

GameCarry uses a test trophy, not a large end-to-end test pyramid. Typed
integration tests provide most of the useful confidence. Small unit tests
protect shared rules. A few smoke tests protect complete user journeys in each
built application.

```text
                 manual and release acceptance
                  native user-story smoke tests
              integration and adapter conformance
                  shared Haxe unit contracts
                 types, formatting, static checks
```

Each layer has one clear job:

- Static checks reject invalid Haxe, generated TypeScript, configuration, and
  dependency state before runtime.
- Unit tests prove shared state changes, codecs, policies, and calculations
  without a platform process.
- Integration tests prove real boundaries. Examples include filesystems, storage
  providers, Electron IPC, Expo adapters, and Caf projections.
- Smoke tests operate one primary story through the built application. They do
  not contain every edge case.
- Manual and release checks cover stores, signing, commercial games, physical
  devices, and facts that automation cannot authenticate yet.

## What tests can share

Share a test only when the platforms share the same semantic contract.

- Shared Haxe logic has one package-owned unit or integration suite. Web,
  desktop, and mobile consume its result. They do not copy its cases.
- Cross-platform stories can share stable names, synthetic fixtures, expected
  semantic results, and accessibility identifiers.
- `test-support/user-stories/` holds this small shared vocabulary. It does not
  contain browser, Electron, Android, or iOS driver commands.
- Web and Electron use separate Playwright drivers. One runs in a browser, and
  one runs in a privileged desktop shell.
- Android uses Maestro against the native accessibility tree. A later iOS lane
  can reuse steps when both applications expose the same semantics.
- Platform setup, native dialogs, permissions, packaging, and recovery stay in
  platform-owned tests.

Do not build one universal browser, Electron, and mobile driver. Such a driver
would hide the platform boundaries that these tests must prove.

## Caf ownership

GameCarry declares test intent through Caf Modeling Language (CML). CML owns
lane identity, scope, dependencies, effect ceilings, and required evidence. It
does not operate Playwright, Electron, Maestro, a simulator, or a device.

The selected native adapter owns the command and host effects. Native
observations report what happened. A terminal receipt can later bind the result
to the declared lane and its committed evidence.

Reusable lane kinds, schemas, projections, evidence contracts, and runner
semantics belong in Caf. GameCarry owns product stories, routes, selectors,
fixtures, application policy, and platform composition. Add a missing generic
contract to Caf through its reviewed dependency workflow before using it here.

## Status vocabulary

Matrix entries use these terms consistently:

- **Current** — the command or lane exists in this repository now.
- **Planned (`GC-…`)** — a named Bead owns implementation of the lane.
- **Release candidate** — run for a release candidate rather than every pull
  request, usually because packaging, signing, a game, or a physical device is
  required.
- **Not applicable** — that platform cannot provide meaningful evidence for the
  risk.

“Planned” is never evidence that a test passed. A PR may claim only current
commands it actually ran.

## Proof layers

| Layer       | What it proves                                                                                                 | What it does not prove                                                                |
| ----------- | -------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------- |
| Contract    | Versioned JSON and typed API shapes accept and reject the intended values.                                     | Filesystem, operating-system, archive, or UI behavior.                                |
| Unit        | A small policy or state transition behaves correctly in memory.                                                | Real adapter behavior or packaging.                                                   |
| Property    | An invariant survives many generated inputs, fault points, or operation sequences.                             | Integration with a particular host API unless the generator drives that API.          |
| Fixture     | Known synthetic directory trees, manifests, bundles, or corrupt inputs produce exact results.                  | Compatibility with an installed commercial game.                                      |
| Integration | Two or more real components cooperate through their public boundary, such as the Node provider and filesystem. | A packaged desktop/mobile application or physical-device behavior.                    |
| Packaged    | The built Electron, Expo, CLI, or release artifact starts with production-like configuration.                  | Store/game interoperability that still requires a device or external application.     |
| Device      | A development or release build works through real Android/iOS capabilities.                                    | Minecraft accepting a handoff unless that final step is also exercised.               |
| Manual      | A human confirms behavior that cannot yet be authenticated automatically, such as a current Minecraft import.  | Repeatable CI coverage; the result must record device, versions, steps, and evidence. |

Snapshots are not a separate layer. A snapshot is useful only when it protects a
semantic property, such as generated TypeScript spelling, a source map, or a
stable diagnostic. Cosmetic snapshots should not replace behavioral tests.

## Platform and milestone conformance

| Surface                            | M0 foundation                                                                                                  | M1 bundle/Windows CLI                                                                           | M2 Electron desktop                                                                      | M3 Android                                                                 | M3 iOS                                                                     | Later cloud/release                                    |
| ---------------------------------- | -------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------- | -------------------------------------------------------------------------- | -------------------------------------------------------------------------- | ------------------------------------------------------ |
| Shared Haxe contracts and policies | **Current:** contract goldens, strict TypeScript, Node runtime                                                 | Unit/property/fixture suites for plans, archive policy, integrity, and rollback                 | Same shared suites                                                                       | Same shared suites                                                         | Same shared suites                                                         | Provider and migration compatibility                   |
| Node CLI                           | **Current:** `version`, `doctor`, and a real-process backup, inspect, verify, and extract of an invented world | Synthetic discover/backup/verify/restore integration                                            | CLI remains a diagnostic/reference surface                                               | Not applicable                                                             | Not applicable                                                             | Provider administration and recovery tools as designed |
| Windows host                       | Host-independent Node coverage only                                                                            | Synthetic Bedrock layout; Windows path/case/lock/process integration; manual current-game check | Packaged Electron smoke and real backup/restore                                          | Not applicable                                                             | Not applicable                                                             | Signed package and upgrade/recovery lanes              |
| macOS/Linux host                   | Development and host-independent Node coverage                                                                 | Provider conformance where behavior is portable; no claim of Windows Bedrock support            | Packaged smoke when supported                                                            | Build host only                                                            | Build host only                                                            | Signed/notarized lanes where supported                 |
| Electron                           | Architecture/config review                                                                                     | Not yet shipped                                                                                 | Main/preload/renderer/utility-process integration, packaged smoke, containment negatives | Not applicable                                                             | Not applicable                                                             | Upgrade and signing matrix                             |
| Expo shared adapters               | Architecture/config review                                                                                     | Not yet shipped                                                                                 | Contract fixtures may be shared                                                          | File/document/share adapter conformance                                    | File/document/share adapter conformance                                    | Expo upgrade and clean-prebuild lanes                  |
| Android device                     | Not applicable                                                                                                 | Not applicable                                                                                  | Not applicable                                                                           | Development-build smoke plus `.mcworld`/pack handoff on a supported device | Not applicable                                                             | Release-build/store lane when distribution begins      |
| iOS device                         | Not applicable                                                                                                 | Not applicable                                                                                  | Not applicable                                                                           | Not applicable                                                             | Development-build smoke plus `.mcworld`/pack handoff on a supported device | Release-build/TestFlight lane when distribution begins |
| Minecraft interoperability         | No copyrighted assets; synthetic schema only                                                                   | Windows release candidate: detection and synthetic restore, then a recorded current-game import | Desktop portable projection and restore acceptance                                       | Recorded current-game handoff/import                                       | Recorded current-game handoff/import                                       | Compatibility matrix by supported game version         |

The milestone columns describe minimum evidence. A later milestone retains all
earlier shared and security gates.

## Risk ownership matrix

| Risk                                                         | Primary proof                                                | Platforms                                  | Fixture/evidence                                                          | Owner                                                    | Release blocking?                             |
| ------------------------------------------------------------ | ------------------------------------------------------------ | ------------------------------------------ | ------------------------------------------------------------------------- | -------------------------------------------------------- | --------------------------------------------- |
| Contract version drift or permissive decoding                | Contract + strict-TypeScript negative                        | Shared                                     | Versioned JSON goldens and exact decode diagnostics                       | `GC-FND.5`, `GC-PLG.1`                                   | Yes when persisted/exchanged data is affected |
| Haxe/Genes output changes meaning or loses strict types      | Generated-output review + strict positive/negative + runtime | Every Haxe-generated package               | Package-neutral reproducer and generated TS/source map where relevant     | Compiler-owning Bead; downstream acceptance in GameCarry | Yes                                           |
| Plugin requests undeclared authority                         | Contract + fixture + policy unit                             | Shared/host adapters                       | Synthetic malicious manifest; exact capability/path diagnostic            | `GC-PLG.1`, `GC-PLG.2`, `GC-QA.2`                        | Yes                                           |
| Path traversal, symlink escape, case/Unicode collision       | Property + adversarial fixture + host integration            | Node/Windows/Expo adapters                 | Synthetic trees only; bounded malicious inputs                            | `GC-PLG.2`, `GC-BND.8`, `GC-QA.2`                        | Yes                                           |
| Stream truncation, partial publication, or overwrite         | Unit + fault injection + real-provider integration           | Shared storage port/Node/provider adapters | Generated byte streams, interruption at each write phase                  | `GC-STO.1`, later provider Beads                         | Yes                                           |
| Archive extraction escape or resource exhaustion             | Property + adversarial fixture                               | Shared/Node/Electron utility process       | Traversal, absolute paths, duplicate names, bombs, corrupt directory      | `GC-BND.8`, `GC-QA.2`                                    | Yes                                           |
| Hash or manifest mismatch is reported as verified            | Unit + fixture + integration                                 | Shared/CLI/desktop/mobile inspect          | Mutated payload and manifest fixtures                                     | Bundle/integrity Bead                                    | Yes                                           |
| Restore loses existing data or cannot roll back              | State-machine property + fault injection + integration       | Windows/Node first; later desktop          | Cancel/fail at every transaction phase; exact recovery evidence           | Transaction/restore Bead                                 | Yes                                           |
| Windows installation detection is wrong                      | Fixture + Windows integration + manual control               | Windows                                    | Synthetic profile layouts; installed/no-install/multiple-profile cases    | Windows discovery Bead                                   | Yes for Windows release                       |
| Electron renderer gains filesystem or Node authority         | Config assertion + integration negative + packaged smoke     | Electron                                   | Malicious renderer requests; exact IPC allowlist                          | Electron/security Beads                                  | Yes                                           |
| Mobile reports import success after only handing off a file  | Adapter unit + device + manual current-game confirmation     | Android/iOS                                | Synthetic `.mcworld`; receipt distinguishes handoff from confirmed import | Mobile handoff Beads                                     | Yes                                           |
| Secrets or host paths leak into logs/artifacts               | Unit redaction + scanner + integration                       | All                                        | Synthetic tokens/paths; scanner reports rule and file, never value        | `GC-QA.2`, `GC-QA.3`                                     | Yes                                           |
| Dependency or toolchain drift makes output unreproducible    | Pin check + clean deterministic build                        | Build hosts                                | Lockfiles, Lix descriptors, two-pass digest                               | `GC-FND.2`, `GC-FND.6`                                   | Yes                                           |
| Package starts in development but not after bundling/signing | Packaged smoke                                               | Electron/Android/iOS                       | Clean package/install/launch record                                       | Release/platform Bead                                    | Yes for that package                          |

## Synthetic-fixture policy

Automated tests use synthetic data by default.

- Fixtures must be small, deterministic, redistributable, and created for the
  test. They must not contain copyrighted Mojang assets, user saves, access
  tokens, account identifiers, or machine-specific absolute paths.
- A test that needs a directory tree creates it under an operation-scoped
  temporary directory and removes it after success and expected failure.
- Binary and archive fixtures document how they were produced and which
  invariant each malformed variant violates.
- Random/property tests record the seed on failure and enforce byte, entry,
  nesting, and time limits.
- Real game data is never required in CI. Owner-provided samples for research
  stay outside the repository and must be redacted before any derived fixture is
  proposed.
- Manual game acceptance records only the minimum non-sensitive evidence:
  platform/device model, OS, app/game versions, fixture identifier, steps,
  expected result, actual result, and reviewer.

## Genes boundary evidence

GameCarry treats generated TypeScript as reviewable compiler output, not as
authored source to patch.

For an ordinary Haxe product change:

1. Compile through the pinned Genes and TypeScript versions.
2. Run the package's runtime tests and the deterministic clean build.
3. Inspect generated TypeScript when the change introduces a new host API,
   generic/nullability boundary, declaration shape, import form, or runtime
   helper.

When strict TypeScript exposes a compiler-owned gap, the focused evidence must
also include:

- a framework-neutral Haxe reproducer;
- the incorrect generated TypeScript and exact diagnostic;
- a positive fixture plus fail-closed negatives that reject nearby unsupported
  shapes;
- idiomatic corrected TypeScript and unchanged classic JavaScript behavior when
  applicable;
- import planning, evaluation order, declarations, source maps, deterministic
  cold/warm compiler-server behavior, and the relevant Genes full gate; and
- the GameCarry pressure fixture pinned to the reviewed merged Genes commit.

Diagnostic text, emitted names, source positions, and generated snapshots are
evidence, not semantic authority. See `AGENTS.md` and ADR 0003 for the complete
compiler workflow.

## Required clean gates by Bead type

These are minimums. A Bead adds narrower risk-driven tests when its acceptance
criteria demand them.

| Bead/change type                             | During development                                                                            | Before PR publication or merge                                                                                                                                   |
| -------------------------------------------- | --------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Documentation, ADR, or policy                | Format the changed files; verify examples against current commands/types.                     | `pnpm format:check`, `pnpm test:secrets`; run `pnpm ci:verify` when the document changes an executable contract or gate.                                         |
| Shared Haxe contract, codec, plan, or policy | Focused package build/tests; valid and invalid fixtures; strict TS compile.                   | `pnpm ci:verify`; record golden count and deterministic digest.                                                                                                  |
| Platform adapter or storage provider         | Provider-neutral suite plus real-adapter integration; typed failure and cleanup cases.        | `pnpm ci:verify`; platform-specific lane; repeated fault/atomicity control when filesystem effects are involved.                                                 |
| Plugin schema or planner                     | Accepted synthetic manifest plus fail-closed unknown/path/capability cases.                   | `pnpm ci:verify`; stable diagnostic paths; no game data or host authority granted by fixtures.                                                                   |
| Archive, restore, security, or crypto        | Unit/property tests, adversarial/resource-bounded fixtures, cancel/fail at every owned phase. | `pnpm ci:verify`; platform integration; independent exact-commit review; all P0 findings closed.                                                                 |
| Genes/compiler compatibility                 | Small GameCarry reproducer first; then the selected Genes worktree's focused tests.           | Complete Genes-required gates, reviewed/merged compiler PR, Lix pin to merge commit, regenerated GameCarry pressure/app targets, exact diagnostic/runtime delta. |
| CLI behavior                                 | Focused command/runtime tests, JSON schema and exit-code cases.                               | `pnpm ci:verify`; deterministic JSON; human output derived from the same typed result.                                                                           |
| Electron/Expo UI or bridge                   | Focused component/adapter tests, strict build, authority-boundary negatives.                  | Clean packaged/development build as appropriate, platform smoke, accessibility checks, and `pnpm ci:verify`.                                                     |
| Release/package configuration                | Clean package/install/launch test; upgrade/recovery case.                                     | Supported OS/device matrix, signing/notarization checks when enabled, dependency/secret scans, release-candidate manual evidence.                                |

The PR description records exact commands, the tested commit, fixture/runtime
scope, deterministic digest when generated output changes, known external
blocks, and any lane that remains planned. “Tests pass” without that scope is
not sufficient evidence.

## Current command routing

The current executable foundation uses:

```sh
pnpm test:contracts          # contract goldens and manifest fixtures
pnpm test:storage            # provider-neutral and Node filesystem suites
pnpm --filter @gamecarry/cli test
pnpm --filter @gamecarry/cli journey --seeds 200 # built CLI, mock game, many seeds
pnpm test:strict-diagnostics # package-neutral Genes pressure fixture
pnpm test:smoke:web          # built browser archive-workspace journey
pnpm test:smoke:desktop      # built Electron window and visible interaction
pnpm test:smoke:mobile:android # release app on its own Android emulator, never on a phone
pnpm test:determinism        # two clean generations and one tree digest
pnpm test:secrets
pnpm format:check
pnpm audit:dependencies
pnpm ci:verify               # complete current pull-request gate
```

The Android smoke command cancels a picker, selects an invented world, makes a
backup, opens it again and checks the missing-game fallback. It requires macOS
or Linux on ARM64, Java 17 or newer, Maestro, and the
[Android tools and system image](../../caf/README.md#the-android-application).
Set `ANDROID_HOME` or use the standard Android Studio SDK location. The runner
reads `apps/mobile/test/smoke/android-device.json` before starting any tool. It
requires the selected image revision and reports other version differences. A
missing prerequisite stops the test with exit code 2. SDK installation stays
with the operator.

Each run creates a new virtual device in a temporary directory. Only one run per
user can build and install at a time. The runner selects two free loopback
ports, starts the emulator without a window and waits for Android and the
package manager. It checks the virtual device's name through the emulator
console and Android before installing the app and again before the flow. Maestro
gets the loopback address of this emulator. The runner does not choose an
existing phone or emulator from the host's list. Launch the command at normal
priority. The runner lowers build priority with `nice` where available and
`taskpolicy -b` on macOS. Applying disk throttling to the whole command can
stall Android's System UI before the test opens GameCarry.

A child process owns the temporary folder and the emulator. It handles
cancellation and loss of the launcher, stops its own process and removes the
folder. A host crash or a forced kill of the owner itself can leave temporary
files. Later runs never remove old folders or stop processes from a saved ID.
The host ADB server stays available to other applications.

The ordinary mobile test runs the same command with fake SDK tools in a
temporary home. It checks selection, installation arguments, cancellation and
cleanup without starting a real Android device. Run the smoke command above for
evidence from the native app.

Gradle resolves the pinned native dependencies and builds only the processor
architecture of the described device. It reuses its local cache on later runs.
Kotlin compiles inside a disposable Gradle process instead of starting a second
persistent daemon. The build uses at most two Gradle workers, a 3 GiB heap, and
1 GiB of class metadata space. These bounds prevent the Expo release graph from
exhausting the smaller generated Gradle defaults. The build ends before the
emulator starts, so the two do not use memory at the same time.

The Caf Test Strategy lane declares network access for this cold Gradle
resolution. The web and desktop smoke lanes do not declare network access.

The web and desktop smoke journeys also run in their normal application tests.
The named smoke commands select only those journeys. The mobile command stays
separate because it requires a native Android runtime. Add the iOS lane when a
local iOS runtime can provide direct picker evidence.

Future commands belong to the Bead that introduces their platform or risk.
Update this matrix in the same change. Each lane needs an owner, fixture policy,
and release consequence.
