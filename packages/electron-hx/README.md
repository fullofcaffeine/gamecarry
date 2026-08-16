# Electron Haxe incubator

This package contains the product-neutral Electron APIs already used by
GameCarry. It is intentionally small. Haxe can expose a closed API and use
asynchronous Electron IPC without a handwritten TypeScript bridge.

GameCarry is the proving ground, not the permanent owner. The Haxe namespace,
API, tests, and documentation contain no GameCarry route, command, policy, or
status type. A later extraction can move this package after real desktop use
proves the boundary. Until then, the package remains private and
GameCarry-local.

## Ownership

- This package owns exact `contextBridge`, `ipcMain`, `ipcRenderer`,
  `utilityProcess`, and utility-worker `parentPort` externs.
- The IPC externs use `genes.ts.Unknown` at each native message boundary.
- `apps/desktop` owns the bridge name, GameCarry status record, window policy,
  channels, codecs, commands, authorization, and lifecycle.
- Electron owns copying and freezing non-function bridge values.
- The renderer never receives `ipcRenderer` or a generic message sender.

The package does not provide a router or command registry. An application must
choose fixed private channels, validate all input, and expose named functions.
The compile fixture checks that generated TypeScript uses `unknown`, not `any`.

The direct utility-process port in Electron is sufficient for the first real
worker tracer. The main process uses `utilityProcess.fork()` and the worker uses
`process.parentPort`. Electron queues messages until the worker registers its
listener.

The package does not add `MessageChannelMain`. That API adds a second port
transfer and routing layer without a current need.

This is not a universal desktop abstraction. Add an Electron API only when a
real GameCarry slice uses and tests it. Keep future Expo APIs in a separate
package because Expo and Electron have different host contracts.

Run the strict compile and generated-output check with:

```sh
pnpm --filter @gamecarry/electron-hx test
```
