# GameCarry CML workspace

`Workspace.hx` is the explicit composition root for GameCarry operations intent.
Folder presence does not add declarations; every declaration included in the
canonical document is listed by the root.

The files have intentionally separate owners:

- `apps/` owns product applications, deployables, hostname, and routes;
- `cli/` describes the command `gamecarry mcworld`. The older commands have no
  description yet;
- `infra/` names the GameCarry environments and the thin operations selection;
- `workspace/` supplies the desired development-tool posture and the concrete
  GameCarry values for Cafetera's reusable Cafops tool-intent schema;
- `craft/` describes what a person does in the desktop application and in the
  Android application, and which test covers it;
- `simulation/` describes the world of the device journey test, and the world of
  an Android phone and a PC. The tests run without Caf;
- `policies/` names product policy refs but grants no effect; and
- `modules/` selects schema handlers from the exact locked Cafetera source.

This workspace describes intent only. It cannot inspect a machine, resolve a
secret, execute a command, approve an effect, claim deployment or health, or
mint an observation or receipt.

## CML authoring

GameCarry uses Cafetera's hosted CML-HX frontend. A class opts in to inline
markup, then it composes schema-owned tags:

```haxe
final owner = source(
  "GameCarry application topology",
  "caf://project/gamecarry/source/caf/apps/GameCarryApps.hx",
);

return
  <gameCarrySystem
    id={id("caf:gamecarry:system:main")}
    title="GameCarry"
    owner={owner}
    scope={projectScope()}
    provenance={provenance(owner)}
    publicOriginId={id("caf:gamecarry:origin:public")}
    publicHostname="gamecarry.f12.co">
    <application
      id={id("caf:gamecarry:app:web-landing")}
      sourceRef={id("caf:gamecarry:source:web-landing")}
      kind={ApplicationKind.StaticWeb}
      buildTaskRef={id("caf:gamecarry:task:web-landing-build")}
      artifactRole={ArtifactRole.StaticSiteRelease}
      deployableRef={id("caf:gamecarry:deployable:web-landing")} />
    <route
      path="/"
      targetDeployableRef={id(
        "caf:gamecarry:deployable:web-landing",
      )} />
    <route
      path="/download"
      targetDeployableRef={id(
        "caf:gamecarry:deployable:web-landing",
      )} />
    <authorityBoundary>
      Authored product topology and route intent only; no runtime status or
      receipt truth.
    </authorityBoundary>
  </gameCarrySystem>;
```

The tags are a readable authoring layer. They do not define a second data model.
Each tag returns a closed Haxe type. The module lowerer then uses the normal
schema validator and canonical CML compiler.

The test suite compares this markup with an independently written typed
reference. Both forms must produce identical canonical CML bytes. This check
prevents an authoring helper from changing product meaning.

Infrastructure and operations markup must not contain commands, executable
paths, process arguments, working directories, process IDs, tool output,
observed status, or secrets. Cafetera's closed Test Strategy schema can name a
runner command label such as `pnpm`. That label is not an arbitrary command and
does not contain the executable path, arguments, working directory, process
state, output, or result. Those facts belong to a trusted native binding or to
runtime evidence.

`workspace/GameCarryCafopsToolset.hx` applies the same rule to development
tools. It names the reviewed Node, pnpm, Lix, Haxe, Git, and Beads selections.
The generic tags and validation remain owned by Cafetera. The exact versions,
lock references, effect, and target policy remain owned by GameCarry.

## CML-first workflow boundary

Stable workflow meaning should start in Test Strategy CML. This includes lane
identity, dependencies, selections, expected effects, and expected evidence.
AgentSpec can tell an agent to use that workflow, but it does not own the test
topology.

`workflows/GameCarryVerification.hx` now describes the current `pnpm ci:verify`
topology with Cafetera's Test Strategy CML. It defines 33 ordered leaf lanes and
one aggregate gate. A fail-closed parity check proves that the native package
scripts still select the same lanes in the same order. The same check reads the
scripts of every package. A new script needs a lane, or a short reason in
`tools/verification/script-inventory.mjs`.

Each lane now selects Caf's `action-backed-run-v1` evidence profile. This
profile requires process, stream, effect, artifact-commit, and receipt-commit
evidence. The profile describes required evidence. It does not create it.

The CML compiler and resolver create a deterministic dependency-first plan. The
declared adapter is still unsupported. The root pnpm command remains the native
bootstrap entry. Its path, arguments, working directory, process state, exit
status, and logs remain native facts. They do not become authored CML or graph
truth.

The consumer fixture builds Caf's version-2 test Action from the real GameCarry
checksum lane. It binds the Action to the plan and native-binding digests. It
also validates clean exit, start failure, cancellation, and uncertain-child
observations. These are deterministic in-memory candidates. No process runs, no
artifact is published, and no receipt is created by this fixture.

`agents/GameCarryVerificationPolicy.hx` contains one AgentSpec CML rule. The
rule points to `caf:test-lane:gamecarry:ci-verify`. It does not repeat the lane
list. This keeps Test Strategy CML as the only workflow-topology owner.

Compiled CML and admitted evidence feed rebuildable graph, headless, search, and
VFS views. These views provide scope, navigation, and explanation. They do not
approve effects, run commands, or prove success.

## First Craft tracer

`craft/GameCarryDesktopCraft.hx` composes the first bounded Craft view. It
describes the desktop library and the check of one backup file. Small files
under `craft/spec/` own each schema's readable CML tags. The view has six
declarations: one application profile, two surfaces, two behavior cases, and one
coverage link.

The tracer links two outside-in behavior cases to the existing desktop smoke
lane. Craft records intent only. GameCarry Haxe still owns the UI, Electron main
still owns native source access, and the isolated worker still owns its attempt.

The direct desktop workflow does not depend on Craft output. See
`docs/architecture/craft-desktop-tracer.md` for the ownership model, Caffeine
comparison, removal path, and possible later extraction.

The GameCarry compatibility proof now calls Cafetera's reviewed Test Strategy
projection with the real compiled workspace, 38-lane catalog, and 34-lane
aggregate plan. The four extra lanes describe web, desktop, and Android smoke
tests, and the device journey. They do not join `ci:verify`.

`GameCarryVerification.hx` imports Caf's public Test Strategy CML-HX tags. Caf's
typed IDs, lane kinds, execution postures, effects, and evidence profiles check
the markup during Haxe compilation. GameCarry does not keep a second
string-based copy of those tags.

The projection golden pins the search-label, VFS-resource, and
headless-read-model digests. The proof also checks that each label points to the
same lane graph node, every VFS descriptor stays portable and mutation-free, and
the query does not advertise an unproved `SearchLabels` backend. This is a real
consumer proof of the generic Caf contract. It is not a search service or test
result.

## The Android application

`craft/GameCarryMobileCraft.hx` describes the Android application and six user
journeys. The Android smoke test covers cancelling the backup picker and making
a backup from an invented world, then reopening it. Four device tests remain
planned. They cover checking a backup, handing a world to Minecraft, saving or
sharing a backup, and accepting a shared world. When a test starts covering a
journey, remove its planned marker and link it to the Android smoke lane in the
same change.

`simulation/GameCarryPhoneHandoff.hx` describes an emulated phone with GameCarry
and a mock game, a PC with the GameCarry command, and the files between them.
The test runs GameCarry on one disposable emulator. The runner owns the device
and deletes its temporary files after shutdown. The build steps run at lower
priority where the host supports it. The emulator and its driver keep normal
interactive scheduling so the Android system can finish its first boot.

`GameCarryDevboxSelections` supplies the optional tool and image references to
the separate `android-smoke` devbox profile. The operations profile still
selects only the default workstation. The Android smoke lane uses Temurin
17.0.20.1, Android SDK command-line tools 12.0, platform tools 35.0.2, Android
Emulator 35.2.10 and Maestro 2.1.0 as its reference versions. The selected SDK
image is `system-images;android-35;google_apis_playstore;arm64-v8a`, revision 8.
This image targets ARM64. These choices describe one test configuration and do
not restrict the architectures that the app can support.

The pinned Caf simulation schema uses extension references for the image,
memory, CPU count, disk and display. The test compares each declaration
independently with
[`android-device.json`](../apps/mobile/test/smoke/android-device.json), the
package in `app.json` and the workspace Expo pin. Run `pnpm test:cafops-cml`
with the pinned Cafetera source available to check agreement. On a public
checkout, run `node --test apps/mobile/test/android-smoke-device.test.mjs` to
validate the JSON, supported ABI and dimensions. Run the adjacent
`android-emulator.test.mjs` with Node to check device selection and cleanup with
fake tools. See
[Cafops on Android](../apps/gamecarry-ops/README.md#android-smoke-intent) for
inspection, planning and smoke test instructions.

## Cafops extraction boundary

GameCarry is the production proving ground for Cafops. Reusable operations
behavior must remain easy to move into Cafetera.

Cafops owns reusable operation schemas, ordered preview rules, planners, backend
seams, effect contracts, evidence, receipts, validators, and conformance
fixtures. GameCarry owns only its product composition. This includes application
IDs, routes, its public domain, deployable choices, policy, environment
bindings, and operator decisions.

Do not add a generic Cafops contract under a `gamecarry.*` name. A temporary
local proof must have a clear extraction seam. Move the proven neutral contract
to Cafetera through its own Bead, worktree, and reviewed pull request.

### Named environments

`infra/GameCarryEnvironments.hx` uses Caf's environment CML to name five uses of
the same desired system:

- a fast disposable local check;
- a complete disposable local staging VM;
- a disposable local production-shaped mirror;
- disposable remote staging; and
- persistent production.

These names are desired intent. They do not mean that a VM, container, remote
host, or production host exists. The declaration contains no native path,
address, credential, provider resource, observed status, Action, or receipt.

A later trusted composition must select an exact native binding. A fresh native
observation must then report what exists. A successful local receipt can support
a later promotion decision, but it cannot authorize production.

The environment schema requires one infrastructure reference. GameCarry keeps
the name `caf:gamecarry:infra-profile:production` for it. No declaration has
that ID now, so the reference is a stable name only.

### Declarations removed on 2026-12-24

Current Cafetera no longer has these schemas, so GameCarry removed its
declarations that used them:

- the infrastructure profile (`caf.system.infra_profile`);
- the build, deploy, health-check, and rollback intents
  (`caf.system.ops_intent`);
- the preview pipeline (`caf.system.cafops.CafopsPreview*`); and
- the Craft convention profile (`caf.system.craft_convention_profile`).

The schemas were removed upstream. The Caf fleet has not yet decided whether to
recover or replace them. The product facts that those declarations held are in
the 2026-12-24 amendment of `docs/decisions/0008-gamecarry-ops-dogfood.md`.
