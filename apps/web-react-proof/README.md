# Haxe-authored GameCarry application shell

This package is the reference application surface for GameCarry's desktop web
renderer. It is deliberately an operational workspace, not the public landing
page:

```text
Haxe component → Genes → strict TSX → Vite → React in Chromium
```

The screen follows one Minecraft Bedrock archive from a source computer to a
phone. It keeps three different facts separate:

- **Verified locally** means the archive bytes passed integrity checks here.
- **Sent to Pixel 9** means the complete archive reached that destination.
- **Awaiting confirmation** means the receiving device or user has not yet
  confirmed the handoff.

That wording is intentional. “Sent” must never imply “restored,” and a local
verification must never imply that another device accepted the archive.

## Desktop and mobile are related, not identical

Desktop uses a persistent navigation rail, archive table, and wider handoff
panel. At phone widths, the same Haxe-authored React DOM screen uses bottom
navigation, stacked device facts, touch-sized actions, and an activity list
instead of squeezing the desktop table.

The shared layer is the product meaning:

- semantic color, spacing, typography, and focus tokens;
- archive facts and actions;
- status vocabulary and accessible names;
- verification behavior and view-model contracts.

An eventual Expo client should reuse those foundations and Haxe view models, but
compose native React Native controls. It should not import this DOM tree or CSS.
Electron can host this React DOM composition because its renderer has the same
platform contract as the browser proof; privileged Electron operations remain
behind typed host adapters.

## Storage destination facts

The application shell now shows the first archive destination list. The list
separates product support from live provider configuration:

- Local or external storage works without a GameCarry account.
- Dropbox and Google Drive use the user's provider account. They are not
  connected in this proof.
- GameCarry Cloud is a planned optional paid service. It is not a requirement
  for local backup or portability.

`StorageDestinationsView` is a closed Haxe record. A trusted host can fill this
record after it inspects its real adapters. The record contains display facts,
not credentials, filesystem paths, provider handles, or mutation callbacks.

The browser proof uses fixed demonstration facts. It cannot grant a folder,
connect an OAuth account, or write an archive. Electron and Expo will own those
effects through typed host adapters. They can reuse the Haxe view model without
reusing this React DOM tree.

See [the UI foundation](../../docs/design/GAMECARRY_UI_FOUNDATION.md) for the
mockups, cross-shell ownership table, status vocabulary, and extraction rules.

## What the proof checks

- Haxe checks component properties and the verification click before generation.
- `syncNote:Null<String>` accepts explicit `null`; optional `eyebrow` is
  omitted. These remain distinct absence contracts.
- `genes.react.React.useState` becomes React's native `useState` hook.
- `@:jsRequire("@radix-ui/react-slot", "Slot")` becomes a normal npm import.
- `@:genes.reactComponent` on the module-level `WorldArchive` function becomes a
  direct named React export.
- TypeScript checks the generated tree with `strict`,
  `exactOptionalPropertyTypes`, `noUncheckedIndexedAccess`, and
  `skipLibCheck: false`.
- The output test requires semantic workspace, mobile-navigation, and live
  status markup. It also requires the closed destination-state union and direct
  destination factory while rejecting `any` and `React.createElement`.
- Playwright proves the desktop and mobile compositions, keyboard focus, reduced
  motion, no narrow-screen overflow, destination claims, and the verification
  update.

For example, this Haxe:

```haxe
final passState = useState(1);

<Slot className="verify-action" onClick={runVerification}>
  <button id="run-proof" type="button">Verify now</button>
</Slot>
```

remains native React state and recognizable TSX. Genes currently retains a small
property object because the imported `Slot` properties must be evaluated before
its child elements. The object is now ordinary TSX scaffolding:

```tsx
const slotProps = {
  className: 'verify-action' as const,
  onClick: runVerification,
};
const slot = (
  <Slot className={slotProps.className} onClick={slotProps.onClick}>
    {/* child elements */}
  </Slot>
);
```

The temporary does not mean that every `<Slot ...>` compiles to a separate
`const props`. Genes keeps it only when Haxe's evaluated order requires a value
to exist before later children are created. Before the retained-props fix, the
same temporary exposed compiler-only linked fields such as `__genesJsxPropValue`
in generated TSX. The merged compiler now changes that safe single-consumer case
to normal property names, while keeping the temporary and therefore the runtime
order. If the object is shared, malformed, or used in an unsupported way, Genes
leaves the internal representation alone rather than guessing that a rewrite is
safe.

## Why the component is a module function

`WorldArchive` is ordinary stateless module-owned behavior, so its Haxe source
is a named function rather than a class containing one static function:

```haxe
@:genes.reactComponent
function WorldArchive(props:WorldArchiveProps):Element {
  return <div className="app-frame">...</div>;
}
```

The module and function intentionally share the name. Haxe distinguishes the
`WorldArchive` module from the `WorldArchive` field inside that module, while
Genes can emit the familiar TypeScript shape:

```tsx
export function WorldArchive(props: WorldArchiveProps): JSX.Element {
  // ...
}
```

The previous `class WorldArchive` was not a React performance setting. It was an
ordinary Haxe class, so Genes preserved its runtime class identity and the
static `Component` field in addition to emitting the callable function. Once the
source no longer asks for that class, the compatibility scaffolding is no longer
needed.

Only `@:genes.reactComponent` belongs on the component. It tells Genes to
validate the function as a React component and internally selects direct module
output. Inline HXX syntax is a build-profile capability: `-D genes.ts` enables
it for this TSX build, so neither the component nor `Main` needs
`@:jsx_inline_markup`, and the HXML does not need the redundant classic-profile
define.

This change deliberately does not promise that every generated expression has
already reached final handwritten formatting. Deterministic JSX layout is a
separate compiler improvement with its own semantic and runtime tests. The
pinned Genes has the state-tuple improvement: `useState(1)` now becomes
`const [passState, setPassState] = useState<number>(1);`.

## Reviewed Genes pin

GameCarry consumes the last merged commit of Genes
[PR #348](https://github.com/fullofcaffeine/genes-ts/pull/348), commit
`5993901f3456b1442a66a46b89f8af0f5cdb16cd` with Git tree
`e80786fce5b8e8ab7d9947b416ccda0428c570d3`. This commit is newer than the
release 2.9.1 that the version label names. The pin also includes
[PR #132](https://github.com/fullofcaffeine/genes-ts/pull/132), which owns the
retained nested HXX props behavior exercised by this application. The Lix
descriptor and `config/toolchain.json` both name that immutable commit; a
sibling checkout or branch name is never dependency authority.

## shadcn/ui and Radix

The shell borrows the useful _open-code_ idea behind shadcn/ui: own the product
composition and tokens instead of depending on a sealed visual component
package. No shadcn component source is copied in this slice. The existing Radix
`Slot` is consumed through a small exact Haxe extern, while all visible product
markup stays authored in Haxe.

We will consider a reusable Haxe component package only after a second real
consumer proves which primitives are genuinely shared. That later decision is
tracked by Bead `gc-d5s.1.13`.

## Run it

From the repository root:

```bash
pnpm --filter @gamecarry/web-react-proof exec playwright install chromium
pnpm dev:renderer
pnpm --filter @gamecarry/web-react-proof build
pnpm --filter @gamecarry/web-react-proof test
pnpm --filter @gamecarry/web-react-proof exec vite preview
```

### What the development command protects

`pnpm dev:renderer` starts one Genes development session. The session compiles
Haxe into a private candidate first. Strict TypeScript checks that complete
candidate before any development output becomes visible to Vite.

If the candidate is valid, Genes publishes it to an ignored tree under
`.genes/renderer/`. Vite reads only that accepted tree. A one-module TSX change
uses React Fast Refresh. A structural change uses a full page reload.

If Haxe or TypeScript rejects an edit, the command reports the error and keeps
serving the previous accepted generation. Fix the Haxe source and save again;
the same process builds and publishes the repair. Do not edit `.genes/renderer/`
or `src-gen/` to fix an error.

The separate development output is intentional. `src-gen/` is checked-in review
evidence created by the ordinary build. A fresh development session has no
accepted-generation record for those older files, so it must not silently adopt
or overwrite them. The ignored development tree starts with one clear owner and
can be removed at any time.

The command also keeps Haxe library inputs inside the project-local
`.genes/haxe-libraries/` cache. `build.dev.hxml` expands the two required pinned
libraries into explicit class paths. This lets the session inspect the complete
compiler invocation before Haxe starts. The ordinary release build continues to
use `build.hxml` and Lix's normal `-lib genes-ts` resolution.

The Lix `haxe` command is a package-manager shim. DevelopmentSession must own
the real compiler server process, so the adapter selects the native Haxe 4.3.7
binary from Lix's version directory. Set `GAMECARRY_HAXE_EXECUTABLE` only when
the native binary is installed at another reviewed location.

For an agent or another host that needs structured events:

```bash
pnpm dev:renderer -- --json
```

The JSON lines report builds, accepted generations, retained failures, compiler
lifecycle, and shutdown. Vite does not parse terminal text to decide whether a
generation is safe.

This package has no Electron APIs, filesystem authority, or cloud requirement.
It proves only the Haxe-to-React application renderer boundary.
