# GameCarry desktop shell

This package is the first Electron composition root for GameCarry. It loads the
existing Haxe-authored React renderer without giving that renderer Node.js,
filesystem, process, credential, or arbitrary Electron access.

## Why this boundary exists

Electron combines a web renderer with privileged desktop processes. A renderer
bug must not become permission to read personal files or run host commands.
GameCarry therefore proves containment before it adds backup operations.

The renderer uses these explicit settings:

- Node integration is off.
- context isolation is on. The preload code and page code do not share one
  JavaScript global environment.
- Chromium process sandboxing is on.
- web security is on.
- permissions, downloads, navigation, redirects, web views, and new windows are
  denied by default.
- a restrictive Content Security Policy permits only bundled application
  resources.

Haxe owns the desktop bridge, its validation, and both private Electron IPC
handlers. Genes emits strict TypeScript. Esbuild only creates the module formats
that Electron requires.

The page receives this closed API:

```ts
{
  status: {
    schemaVersion: 'gamecarry.desktop-shell-status@1',
    runtime: 'electron',
    authority: 'presentation-only',
    exposesPrivilegedCommands: false
  },
  inspectShell(request),
  cancelOperation(request),
  onOperationEvent(listener)
}
```

`inspectShell` is the first read-only command. It reports the same inert status
record shown above. It does not scan the computer or read files.

Each request has a fixed schema and an identifier. The main process receives the
request as an untrusted `unknown` value. Haxe then checks the complete object
before trusted code uses it.

For example, this request is accepted:

```ts
{
  formatVersion: 'gamecarry.desktop.inspect-request@1',
  requestId: 'desktop-view-1'
}
```

An unknown version, extra field, accessor, class instance, invalid identifier,
or unauthorized renderer is rejected. The response contains a stable issue. It
does not echo the rejected value.

An accepted inspection emits two events. Sequence `1` means accepted. Sequence
`2` means completed. The preload validates each event before the page receives
it.

The cancellation request can name only an operation identifier. The current
read-only inspection finishes immediately, so cancellation reports `not-active`.
Active cancellation starts with the later utility-process engine slice.

`DesktopOperationAdapter` defines the next event boundary. It copies one shared
operation event and adds the renderer request ID. It cannot change the event
sequence, phase, byte count, terminal status, or receipt reference.

The current inspection stub still emits its existing shell events. This slice
does not connect the Electron shell to real bundle verification yet. See
[`docs/OPERATION_EVENTS.md`](../../docs/OPERATION_EVENTS.md) for the shared
model.

There is no generic IPC sender. The page never receives `ipcRenderer`, a channel
name, a host path, or file bytes. Later operations will add one named method for
each reviewed command. Privileged effects will run outside the renderer.

The exact product-neutral `contextBridge`, `ipcMain`, and `ipcRenderer` bindings
live in `packages/electron-hx`. That private incubator contains no GameCarry
policy or command types. It is shaped for later mechanical extraction.

GameCarry keeps the bridge name, channel names, command schemas, origin policy,
and lifecycle in this application. Electron and Expo will remain separate host
packages.

## Run it

Use the repository-pinned Node and pnpm versions, then run:

```bash
pnpm dev:desktop
```

The command builds the existing Haxe renderer, compiles the Electron main and
preload entries with strict TypeScript, and launches the local application.

## Test it

```bash
pnpm --filter @gamecarry/desktop test
```

The focused test checks the static policy and launches the real Electron binary
as an isolated child process. The smoke path uses the production shell.

It proves these results:

- The Haxe UI renders without Node globals.
- Only the closed named bridge reaches the page.
- A valid inspection produces exact ordered events and a typed result.
- Wrong versions and extra byte fields fail closed.
- Event cleanup prevents later delivery.
- New windows and external navigation remain denied.

The test does not enable Chromium's remote-debugging bypass.

This slice does not create an installer, sign an application, expose backup
commands, cancel active engine work, or start a utility process. Those are later
desktop tasks.

## Plugin containment is not renderer authority

`CurrentPlatformContainmentReports.electronRenderer()` records
`presentationOnly`. The renderer bridge does not expose plugin sessions, native
paths, provider URIs, credentials, or a generic IPC sender. A renderer request
therefore cannot become a plugin filesystem or process effect.

Future desktop plugin effects belong in a separately reviewed main or utility
process adapter. That adapter must satisfy the engine's native-containment
conformance suite before the renderer receives any named backup command.

The boundary follows Electron's official
[security checklist](https://www.electronjs.org/docs/latest/tutorial/security),
[context isolation guidance](https://www.electronjs.org/docs/latest/tutorial/context-isolation),
and
[sandbox guidance](https://www.electronjs.org/docs/latest/tutorial/sandbox/).
