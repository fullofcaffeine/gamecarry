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

Haxe owns the status schema, constructs its value, and calls Electron's
`contextBridge`. Genes emits strict TypeScript, and esbuild only converts that
generated module graph to the CommonJS format required by a sandboxed Electron
preload:

```ts
{
  status: {
    schemaVersion: 'gamecarry.desktop-shell-status@1',
    runtime: 'electron',
    authority: 'presentation-only',
    exposesPrivilegedCommands: false
  }
}
```

There is no generic IPC sender. There are no path strings or file bytes. Later
desktop commands will add one validated method per operation through a separate
contract and will run privileged effects outside the renderer.

The exact product-neutral `contextBridge` binding lives in
`packages/electron-hx`. That private incubator package has no GameCarry policy
or command types. It is shaped for later extraction after real use proves its
API. GameCarry-specific bridge names and values remain in this application.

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

The focused test checks the static security policy and launches the real
Electron binary as an isolated child process. A dedicated smoke entry uses the
same production shell and returns one closed observation. It proves that the
Haxe UI renders, Node globals are absent, the bridge contains only status data,
new windows are denied, and external navigation does not replace the local
application. The test does not enable Chromium's remote-debugging bypass.

This slice does not create an installer, sign an application, expose backup
commands, or start a privileged utility process. Those are later desktop tasks.

The boundary follows Electron's official
[security checklist](https://www.electronjs.org/docs/latest/tutorial/security),
[context isolation guidance](https://www.electronjs.org/docs/latest/tutorial/context-isolation),
and
[sandbox guidance](https://www.electronjs.org/docs/latest/tutorial/sandbox/).
