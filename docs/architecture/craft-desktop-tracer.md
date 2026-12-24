# Desktop Craft tracer

GameCarry now describes one desktop journey in Craft CML. The journey starts
before the user configures a backup source. It ends at the returning archive
workspace.

Craft is a readable product specification. It is not a UI generator or a runtime
service.

## What the tracer describes

The tracer contains six Caf declarations:

- one portable desktop application profile;
- one onboarding surface;
- one archive workspace surface;
- one first-run behavior case;
- one returning-user behavior case; and
- one link to the existing desktop smoke-test lane.

A seventh declaration, a Craft convention profile, was removed on 2026-12-24.
Current Cafetera no longer has that schema. The amendment in
`docs/decisions/0008-gamecarry-ops-dogfood.md` records the guidance it held.

The behavior cases use Given, When, Then, failure, authority, and removal
statements. These statements explain the expected result before a reader opens
the implementation or test.

The first-run case keeps two facts separate:

- The Electron host can be connected or unavailable.
- A backup source can be configured or missing.

A missing source does not mean that the host failed. A connected host with no
source must show onboarding. It must not show a dead verification card.

The returning case describes the archive workspace. Verification is one action
inside that workspace. It is not the complete application shell.

## Who owns each part

Craft owns stable intent and relationships. The CML compiler validates those
records and can project supported records into the Caf graph.

GameCarry Haxe owns navigation, layout, copy, components, and renderer state.
Electron main owns native paths, source selection, filesystem access, and worker
control. The isolated worker owns its bounded verification attempt. Validated
evidence and receipts own terminal claims.

The renderer receives typed logical source information. It does not receive a
native path. Craft does not grant a filesystem or process capability.

The existing `test:smoke:desktop` lane remains the native evidence owner. The
Craft coverage record links behavior to that lane. It does not claim that the
test ran or passed.

## Direct development remains available

Craft is removable. The desktop app still builds, runs, and tests through its
normal Haxe, Genes, Electron, and Playwright commands. No native command reads a
generated Craft result to decide whether it can run.

The Craft-assisted check adds contract validation before native checks. If the
Craft files are removed later, the direct native workflow still exists.

## Why the Caf lock moved

The previous GameCarry Caf lock used the first conformance-case schema. That
schema linked IDs and evidence. It could not store readable Given, When, Then,
failure, authority, or removal statements.

Caf PR #28 added those fields and changed the conformance schema to version 2.
GameCarry selects the already-merged Caf commit through its exact source lock.
No unmerged Caf branch is used.

## What we learned from Caffeine

Caffeine proves a broader Craft workflow. It describes several surfaces, fronts,
behaviors, test links, policies, and an assembly.

GameCarry reuses the same accepted Caf contracts and these useful rules:

- Start with user-visible behavior.
- Keep native execution outside Craft.
- Link behavior to existing evidence lanes.
- Keep the Craft path removable.
- Separate schema vocabularies into small CML authoring files.

GameCarry does not copy Caffeine's product model. It does not add a full Front
or Assembly model in this tracer. Those relationships need a concrete GameCarry
use before they add value.

## Possible later extraction

The following items remain product-local:

- onboarding and archive workspace meaning;
- navigation destinations;
- GameCarry source and verification states;
- Electron source selection; and
- GameCarry smoke-test expectations.

A reusable Caf change needs a second independent consumer. One current gap is
that the selected Application Surface module has no graph projector. GameCarry
still compiles and validates its surfaces. A later Caf change can add a generic
surface projection after GameCarry and Caffeine prove the required graph shape.

Do not extract a route, component, Electron permission, provider fact, or
GameCarry state label into Caf.

## Verification

Run these focused checks with the pinned Node and Caf source selection:

```sh
pnpm test:cafetera-contract
pnpm --filter @gamecarry/gamecarry-ops-hx test
pnpm --filter @gamecarry/gamecarry-ops test
```

The desktop smoke lane is still the native evidence owner. Its public command
builds the app and its Haxe-authored worker fixture before Playwright starts:

```sh
pnpm test:smoke:desktop
```

The smoke suite exercises both Craft cases. One launch starts with a configured
source and opens the returning workspace. A second launch starts with no source,
selects a real fixture through the Electron-main picker boundary, opens the
workspace, and verifies that bundle. The test replaces the operating system
dialog result, but it uses the real typed renderer, preload, IPC, main process,
utility worker, and receipt path.

The repository-wide acceptance command remains `pnpm ci:verify`.
