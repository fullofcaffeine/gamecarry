# Haxe-authored React browser proof

This small application proves the browser UI seam GameCarry will use before the
product grows around it:

```text
Haxe component → Genes → strict TSX → Vite → React in Chromium
```

It is intentionally a real interface rather than a synthetic compiler test. The
screen presents a local world archive and lets the user record another
verification pass. React owns the state update, Radix owns the imported `Slot`
component, and Playwright's pinned Chromium executes the bundled result.

## What the proof checks

- Haxe checks the component properties and click event before generation.
- `syncNote:Null<String>` accepts an explicit `null`; the optional `eyebrow`
  property is omitted. This exercises two distinct absence contracts.
- `genes.react.React.useState` becomes React's native `useState` hook.
- `@:jsRequire("@radix-ui/react-slot", "Slot")` becomes a normal named npm
  import. There is no Haxe wrapper component at runtime.
- TypeScript checks the generated tree with `strict`,
  `exactOptionalPropertyTypes`, `noUncheckedIndexedAccess`, and
  `skipLibCheck: false`.
- A focused output test rejects `any`, `React.createElement`, and a missing
  native hook or Radix import.
- Playwright opens the Vite build in its pinned Chromium revision, clicks the
  control, and verifies that the rendered pass counter changes.

For example, this Haxe:

```haxe
final passState = useState(1);

<Slot className="verify-action" onClick={runVerification}>
  <button id="run-proof" type="button">Run another pass</button>
</Slot>
```

remains recognizable TSX. Genes currently retains a small, typed HXX property
carrier while it validates the imported component:

```tsx
const passState: UseStateResult<number> = useState(1);
const pass = passState[0];

const slotProps = {
  __genesJsxPropName: 'className',
  __genesJsxPropValue: 'verify-action',
  // ...the typed onClick link in the compiler-owned property chain
};

<Slot className={slotProps.__genesJsxPropValue} onClick={runVerification}>
  <button id="run-proof" type="button">
    Run another pass
  </button>
</Slot>;
```

`UseStateResult` is Genes' type-only name for React's positional state tuple;
the value at runtime is still the array returned directly by `useState`.

The temporary's exact name is intentionally not an API. The focused test instead
asserts the durable output contract: direct React and Radix imports, native TSX,
native `useState`, strong nullable/optional properties, and no `any` in the
authored component module. Removing the carrier is tracked in Bead `gc-d5s.1.9`
as a separate Genes output-quality improvement rather than hidden by this proof.

## Run it

From the repository root, install Playwright's Chromium revision once, then run
the proof with the pinned Node and pnpm versions:

```bash
pnpm --filter @gamecarry/web-react-proof exec playwright install chromium
pnpm --filter @gamecarry/web-react-proof build
pnpm --filter @gamecarry/web-react-proof test
pnpm --filter @gamecarry/web-react-proof exec vite preview
```

This package deliberately has no Electron APIs or elevated browser privileges.
It proves only the browser rendering boundary; the desktop shell is a separate
slice.
