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

See [the UI foundation](../../docs/design/GAMECARRY_UI_FOUNDATION.md) for the
mockups, cross-shell ownership table, status vocabulary, and extraction rules.

## What the proof checks

- Haxe checks component properties and the verification click before generation.
- `syncNote:Null<String>` accepts explicit `null`; optional `eyebrow` is
  omitted. These remain distinct absence contracts.
- `genes.react.React.useState` becomes React's native `useState` hook.
- `@:jsRequire("@radix-ui/react-slot", "Slot")` becomes a normal npm import.
- TypeScript checks the generated tree with `strict`,
  `exactOptionalPropertyTypes`, `noUncheckedIndexedAccess`, and
  `skipLibCheck: false`.
- The output test requires semantic workspace, mobile-navigation, and live
  status markup while rejecting `any` and `React.createElement`.
- Playwright proves the desktop and mobile compositions, keyboard focus, reduced
  motion, no narrow-screen overflow, and the verification update.

For example, this Haxe:

```haxe
final passState = useState(1);

<Slot className="verify-action" onClick={runVerification}>
  <button id="run-proof" type="button">Verify now</button>
</Slot>
```

remains native React state and recognizable TSX. Genes currently retains a small
typed HXX property carrier while validating the imported component. Its removal
is tracked separately by Bead `gc-d5s.1.9`; this application does not patch or
hide generated output.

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
pnpm --filter @gamecarry/web-react-proof build
pnpm --filter @gamecarry/web-react-proof test
pnpm --filter @gamecarry/web-react-proof exec vite preview
```

This package has no Electron APIs, filesystem authority, or cloud requirement.
It proves only the Haxe-to-React application renderer boundary.
