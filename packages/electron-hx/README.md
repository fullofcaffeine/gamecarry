# Electron Haxe incubator

This package contains the first product-neutral Electron API used by GameCarry.
It is intentionally small: Haxe can expose one closed, typed value through
Electron's `contextBridge` without a handwritten TypeScript wrapper.

GameCarry is the proving ground, not the permanent owner. The Haxe namespace,
API, tests, and documentation contain no GameCarry route, command, policy, or
status type. A later extraction can move this package after real desktop use
proves the boundary. Until then, the package remains private and
GameCarry-local.

## Ownership

- This package owns exact product-neutral Electron externs and their conformance
  tests.
- `apps/desktop` owns the bridge name, GameCarry status record, window policy,
  lifecycle, and future command authorization.
- Electron owns copying and freezing non-function bridge values.
- The renderer never receives `ipcRenderer` or a generic message sender.

This is not a universal desktop abstraction. Add only Electron APIs that a real
GameCarry slice uses and can test. Keep future Expo APIs in a separate focused
package because Expo and Electron have different host contracts.

Run the strict compile and generated-output check with:

```sh
pnpm --filter @gamecarry/electron-hx test
```
