# GameCarry desktop shell

This package runs the first real GameCarry engine operation inside Electron. The
operation verifies one portable bundle in a separate utility process.

The React renderer stays sandboxed. It cannot read files, open Node modules,
choose a native path, or send an arbitrary Electron message.

## Why the worker exists

Bundle verification reads an archive, hashes its bytes, and writes a receipt.
Those actions need filesystem access. The renderer must not receive that access,
because renderer code handles display content and user interaction.

Electron supplies a utility process for bounded native work. A utility process
is a separate child process with Node APIs and a direct parent message port.
GameCarry starts a fresh process for each verification request.

This separation gives the application a clear failure boundary. If the worker
crashes, the renderer stays alive. The main process records an unresolved
operation instead of reporting success.

## Small mental model

```text
renderer sourceId
  -> main process resolves one private source binding
  -> fresh utility process runs the Haxe verifier
  -> main process validates events and receipts
  -> renderer receives progress and receipt references
```

A source binding connects an opaque renderer name to a native source. For the
current local proof, it contains these private values:

```text
sourceId       = smoke-source
sourceRoot     = /private/native/storage/root
sourceObjectId = .gamecarry-object.gpb.partial
```

The renderer sends only `sourceId`. The main process sends the other values to
the utility process. The main process never sends them back to the renderer.

## Renderer API

Haxe owns the complete API that the preload exposes:

```ts
{
  status: () => Promise<DesktopShellStatus>,
  selectSource: (request: DesktopSourceSelectRequest) => Promise<DesktopSourceSelectResponse>,
  verifyBundle: (request: DesktopVerifyRequest) => Promise<DesktopVerifyResponse>,
  cancelOperation: (request: DesktopCancelRequest) => Promise<DesktopCancelResponse>,
  onOperationEvent: (listener: OperationEventListener) => () => void
}
```

`status()` asks the main process for the current logical source:

```ts
{
  schemaVersion: 'gamecarry.desktop-shell-status@1',
  runtime: 'electron',
  authority: 'bounded-worker-operations',
  exposesPrivilegedCommands: true,
  sourceId: 'selected-bundle'
}
```

The main process creates this value from its validated source binding. The
preload validates the reply before the renderer receives it. A connected host
can return `sourceId: null`. That value means the app is ready to show
onboarding, but the user has not selected a backup.

`exposesPrivilegedCommands` says that the exact desktop bridge is available. It
does not say that a backup is selected, and it does not give general host access
to the renderer. The bridge contains no native path, file bytes, Electron
object, or generic command runner.

The application opens on the library. "Check a backup file" in the window header
opens the check and, when no file is chosen, the system file picker. The Haxe
renderer sends only a request ID. Electron main opens the picker, keeps the
selected path private, and returns the logical ID `selected-backup`. Cancelling
the picker does not change the current source or create a verification claim.

The status bar at the bottom of the window is always visible. It says
`Checker ready` when the window can reach Electron main. It says
`Checker unavailable` only for a bridge or main-process failure.

The renderer can submit this exact request:

```ts
{
  formatVersion: 'gamecarry.desktop.verify-request@1',
  requestId: 'verify-selected-bundle-1',
  sourceId: 'selected-bundle'
}
```

The main process treats the request as an untrusted `unknown` value. The Haxe
codec rejects an unknown version, extra field, accessor, class instance, invalid
identifier, or unauthorized renderer.

## What the utility process does

The worker entry is `DesktopUtilityWorker.hx`. Genes compiles it to strict
TypeScript. Esbuild packages the result as CommonJS for Electron and the pinned
ZIP libraries.

The worker does these actions in order:

1. It receives one closed start message from the main process.
2. It opens the private root through `LocalFilesystemStore`.
3. It runs the shared `BundleVerificationOperation`.
4. It publishes canonical operation events through `process.parentPort`.
5. It returns canonical operation and verification receipt text.

The worker uses the same Haxe engine and Node storage adapter as the CLI. It
does not contain a second verifier or an Electron-specific success rule.

Electron structured clone carries the messages between processes. The private
protocol permits bounded strings and canonical JSON text. It does not permit
archive bytes, filesystem handles, Electron objects, or native error objects.
Problem and recovery codes use a closed machine-readable grammar such as
`bundle.verification.cancelled`. A path, native error message, or other
free-form text fails validation before main can forward it to the renderer.

## What the main process proves

The main process does not trust a worker message because it came from a child
process. `DesktopWorkerSupervisor` validates each message again.

For every event, the supervisor proves these facts:

- The request and operation identifiers match the active attempt.
- The event JSON is canonical shared-contract output.
- The event sequence has no gap or duplicate.
- The event belongs to the expected operation.
- The renderer event publisher accepted the event.
- The admitted prefix remains below the configured event limit.

For the final result, the supervisor also proves these facts:

- The operation receipt is canonical.
- Both receipt identifiers are the exact identifiers issued by main.
- Its digest matches its exact canonical bytes.
- Its timeline matches every admitted event.
- Its terminal event names the same receipt.
- A successful operation links the exact verification receipt.
- A cancelled or failed operation has the matching problem code.

Only this complete chain can produce `completed`, `cancelled`, or `failed`. The
renderer receives receipt identifiers and digests, not full native evidence.

## Cancellation and recovery

The renderer cancels one exact active operation identifier. The main process
sends a closed cancellation message to the worker for that operation. The Haxe
cancellation token stops the active bounded read at its supported checkpoints.

A normal cancellation produces a terminal operation receipt with status
`cancelled`. A worker crash, malformed message, skipped event, receipt mismatch,
or dispatch error cannot produce a terminal receipt.

One request and source identity can start only one worker attempt. A repeated
identity is rejected and cannot repeat privileged work. A retry must use a new
request identifier, which creates a distinct operation and receipt identity.
Each renderer lifetime includes a secure-context UUID in its request IDs, so a
window reload cannot accidentally reuse an identity that Electron main still
reserves. The supervisor also admits only one live privileged worker at a time.
A terminal result settles the operation, but it does not release process
capacity. Capacity is released only after Electron reports that the child
exited. If the termination request fails or throws, main stops new workers until
an exit event proves that the old child is gone.

In those cases, the supervisor records this recovery information:

```ts
{
  kind: 'worker-exited' | 'protocol-rejected' | 'worker-failed' | 'dispatch-failed',
  lastSequence: 0,
  code: 'desktop.worker.exited-nonzero'
}
```

The response outcome is `unresolved`. A later request starts a fresh utility
process. It cannot reuse the failed process state. Main also retains a
synchronous worker-start failure before any child process exists.

## Electron containment

The renderer uses these Electron settings:

- Node integration is off.
- Context isolation is on.
- Chromium process sandboxing is on.
- Web security is on.
- Permissions, downloads, redirects, web views, and new windows are denied.
- The Content Security Policy permits only bundled application resources.

The application allows one exact top-level URL:
`gamecarry-app://shell/index.html`.

The desktop build pins the independent, MIT-licensed
[`electron-hx`](https://github.com/fullofcaffeine/electron-hx) 0.4.1 release
through `haxe_libraries/electron-hx.hxml`. That library owns only the exact APIs
for `contextBridge`, IPC, `utilityProcess`, and `process.parentPort`. GameCarry
owns all command names, schemas, paths, source bindings, authorization, recovery
policy, and success rules.

The original `packages/electron-hx` incubator remains in this repository until
both GameCarry and Caffeine pin the accepted replacement. The desktop build no
longer compiles through that relative source path.

## Local source binding

The product flow uses the system file picker. Electron main turns the selected
path into one private source binding. The renderer receives only the fixed
logical ID `selected-backup`.

The composition also accepts one source binding from three environment
variables. This separate path exists for deterministic development and smoke
tests.

```text
GAMECARRY_DESKTOP_SOURCE_ROOT
GAMECARRY_DESKTOP_SOURCE_ID
GAMECARRY_DESKTOP_SOURCE_OBJECT_ID
```

Set all three variables or none of them. A partial binding stops application
startup. If no binding exists, the shell starts in onboarding and asks the user
to choose a `.gpb` file.

Source selection is disabled while the utility worker can still be active. A new
selection replaces the previous private binding only after main validates the
new value.

## Desktop application window

The renderer is a Haxe-authored React application in the
[Shelf design](../../docs/design/shelf/README.md). It has a window header, a
navigation rail, one place at a time, and a status bar. Only the place scrolls.

| Place   | What it shows                                                                                               |
| ------- | ----------------------------------------------------------------------------------------------------------- |
| Library | The shelf with one cover for each game that has a plugin, and the checks of this session.                   |
| Game    | What GameCarry can do with Minecraft Bedrock in this app today. A function that is not built has no button. |
| Check   | The chosen `.gpb` file, the three stages that the verifier reports, and the verdict with its receipt.       |

The window can start one check, request cancellation, or choose another file.
The main process still owns the source binding and utility worker. A check keeps
running while a person looks at another place.

The result language is exact. A completed operation is not automatically a
verified backup. The screen says `Backup verified` only when the terminal
response contains a verified bundle receipt. A cancelled or failed check says
that it tells nothing about the backup.

The verifier reports three stages and no event for each file. So the window
shows no square or list line for a file. The left column of the check is the
place for them.

### How the renderer is divided

All paths are below `renderer/src-hx/gamecarry/desktop/renderer/`.

| File                                                   | Owner of                                                                                    |
| ------------------------------------------------------ | ------------------------------------------------------------------------------------------- |
| `check/CheckMachine.hx`                                | The rules of the check as one pure function: late events, request identities, cancellation. |
| `check/CheckControl.hx`                                | The calls to the desktop host. Each answer goes through `CheckMachine.step`.                |
| `check/CheckWords.hx`                                  | Every sentence of the check, and the product status words.                                  |
| `check/CheckPlace.hx`                                  | The check screen: file, stage list, verdict.                                                |
| `shell/AppShell.hx`                                    | The window, the current place, Escape, and the keyboard focus.                              |
| `shell/Rail.hx`, `StatusBar.hx`, `Glyph.hx`, `Page.hx` | The rail, the status bar, product drawings, and page access.                                |
| `library/`, `game/`                                    | The shelf with its cover drawing, the plugin dialog, and the game page.                     |

`CheckMachineTest.hx` in `test-hx` tests the rules without React or Electron.
`renderer/test/desktop-app.test.mjs` tests the screens in a browser.

### Theme and styles

GameCarry owns the colors in
[`ShelfTheme.hx`](../../packages/design-tokens/src-hx/gamecarry/design/ShelfTheme.hx).
Buttons, chips, icons, and the dialog come from the
[`ui-hx`](https://github.com/fullofcaffeine/ui-hx) library, pinned in
`haxe_libraries/ui-hx.hxml`.

The Content Security Policy is `style-src 'self'`, so no code can add a style
element. `pnpm build:theme` runs a small Haxe program that checks the contrast
of the light and the dark palette and writes `renderer/src-gen/shelf-theme.css`.
A color pair that is hard to read stops the build. `renderer/src/styles.css`
owns the layout and uses only the `--ui-*` variables for color.

The window follows the light or dark appearance of the system. It supports
reduced motion and forced colors.

## Run it

Use the repository-pinned Node and pnpm versions.

```bash
pnpm dev:desktop
```

This command builds the Haxe renderer, main process, preload, and utility
worker. Then it starts the Electron application.

## Test it

```bash
pnpm --filter @gamecarry/desktop test
```

The focused checks cover these cases:

- strict Haxe-to-TypeScript generation for every Electron entry.
- exact request and worker-message validation.
- accessors, class instances, proxies, extra fields, and archive-byte fields.
- worker crash, restart, cancellation, malformed messages, event gaps, duplicate
  events, and receipt mismatches.
- one real verified bundle in an Electron utility process.
- one real 16 MiB bundle cancelled during hashing.
- path, object-identifier, and archive-byte absence from renderer output.
- sandbox settings, navigation policy, and the Content Security Policy.
- Haxe-authored React, strict generated TSX, and the production Vite build.
- the rules of the check: late events, old request identities, and cancellation.
- keyboard use: arrow keys on the shelf, Escape, and the focus after each move.
- the exact main-owned logical source ID that reaches the renderer.
- missing-preload fallback and fresh request identity after renderer reload.

The smoke test uses the production shell and real Electron binary. It does not
enable Chromium remote debugging.

## Current limits

This slice does not create an installer, sign the application, or publish
operation receipts to a durable journal.

The window follows the appearance of the system and has no setting for it. The
list of checks is kept only until the app closes.

The screen supports one selected source at a time. Electron main keeps that
selection in memory, so the user must select it again after the app restarts.
The environment-based source binding remains available for deterministic
development and smoke tests.

The bundle-verification receipt already uses its reviewed durable sidecar. The
operation receipt remains canonical in-memory evidence in this slice.

The worker proves bundle verification only. It does not grant plugin effects,
backup creation, restore, arbitrary filesystem access, or process execution.
Those commands need separate typed contracts and containment evidence.

See [`docs/OPERATION_EVENTS.md`](../../docs/OPERATION_EVENTS.md) for the shared
event and receipt model.
