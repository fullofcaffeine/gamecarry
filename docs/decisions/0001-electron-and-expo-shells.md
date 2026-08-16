# ADR 0001: Electron desktop and Expo mobile shells

- **Status:** Accepted
- **Date:** 2026-07-31
- **Decision owner:** GameCarry
- **Tracked by:** `GC-FND.7`, later `GC-DESK.*` and `GC-MOB.*` Beads

## Context

GameCarry needs a privileged desktop application for large filesystem, hashing,
archive, process, and restore operations. It also needs Android and iOS flows
that work with document providers and the target game's native import UI.

The semantic core is written in Haxe and emitted as strict TypeScript by Genes.
The shell choice should reuse that core without pretending desktop and mobile
have the same filesystem authority or user experience.

## Decision

Use Electron for the desktop shell and Expo/React Native development builds for
the mobile shell.

Desktop process boundaries are mandatory:

- the **renderer** (the process drawing the web UI) is sandboxed and has no Node
  integration;
- **preload** (the narrow bridge installed before UI code runs) exposes a small
  immutable typed surface through Electron's context bridge;
- the **main process** owns windows, dialogs, lifecycle, and worker supervision;
  and
- an Electron **utility process** (a separate worker with deliberately granted
  Node authority) owns scanning, hashing, archive work, and restore effects.

Large payload bytes do not cross renderer IPC. IPC carries typed commands,
opaque handles, progress, results, and receipts.

On mobile, use supported Expo FileSystem/FileHandle, DocumentPicker, Sharing,
SecureStore, and AuthSession capabilities first. File and document references
remain opaque host-created values. Add a product-local Expo module in
Swift/Kotlin only after a measured capability Bead proves that supported APIs
and vetted packages cannot satisfy bounded ZIP64 (the ZIP extensions for large
files/entry counts), hashing, provider-URI lifetime, or file-handoff
requirements.

The Haxe domain and use-case layers remain shell-neutral. React DOM and React
Native may share state, validation, design tokens, icons, and view models;
component reuse is optional when the interactions differ.

GameCarry is also the proving ground for narrow host bindings. Product-neutral
Electron externs start in `packages/electron-hx`, while GameCarry-specific
bridge names, commands, window policy, and lifecycle remain in `apps/desktop`.
Future Expo externs use a separate focused package. Each incubator stays private
until real use proves a small API that can be extracted mechanically without
GameCarry policy.

## Why

Electron gives the desktop engine direct access to the mature Node ecosystem
while its process model can isolate the renderer from filesystem authority. Expo
provides the supported mobile document/share/auth flows and a controlled path to
narrow native functionality. Both consume Genes-generated TypeScript, keeping
Haxe as the principal semantic surface.

## Consequences

- Electron security options become release gates, not preferences.
- Electron bridge values, request codecs, private IPC handlers, and
  `contextBridge` calls are Haxe-authored.
- Genes emits strict TypeScript. A bundler supplies Electron's required main and
  sandboxed-preload module formats.
- The product-neutral incubator contains only exact Electron externs. GameCarry
  owns channel names, schemas, origin policy, and command behavior.
- Desktop effects run outside the renderer, which adds RPC and lifecycle work.
- Expo Go is not the acceptance environment; development builds/prebuild are.
- Some UI code will remain platform-specific.
- A local native module requires its own ADR, benchmarks, Swift/Kotlin tests,
  and capability boundary.
- The core must remain portable enough that another shell can be added later.

## Alternatives considered

### Tauri 2 first

Credible later, but it would move substantial privileged behavior into Rust and
native layers before the Haxe/Genes product core is proven. Rejected as the
first shell, not as a future adapter.

### One React Native Web UI everywhere

Deferred. Maximizing component reuse is less important than natural desktop
backup/restore and mobile handoff experiences.

### Direct effects in the renderer

Rejected. A renderer compromise must not become filesystem, credential, or
process authority.

## Revisit when

- a measured Electron limitation prevents required desktop behavior;
- a second shell can consume the existing ports without changing core policy; or
- the mobile capability spike proves a specific native module is necessary.
