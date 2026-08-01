# Web React proof instructions

This package is the Haxe-authored React DOM reference surface. The repository
root `AGENTS.md` applies in full; these rules narrow it for this package.

- Keep the visible application composition in Haxe under `src/`. Generated
  `src-gen/` files are evidence, never an editing surface.
- Treat the package as an application-shell proof, not as the public marketing
  site. The landing page gets a separate entry/package and may share tokens and
  small primitives without inheriting this shell's navigation.
- Prefer semantic CSS classes and CSS custom-property tokens over long utility
  strings embedded in Haxe. Responsive behavior must cover narrow phone,
  tablet, and desktop widths without turning the interface into a magazine
  layout.
- Keep npm UI behavior behind small, exact Haxe externs or facades. shadcn/ui
  source may be inspected and adapted, but generated TSX is not the product
  source of truth. Preserve upstream license/provenance for copied code.
- New interactions need accessible names, visible keyboard focus, reduced
  motion, and deterministic browser assertions. Tests should assert semantic
  state and product claims, not fragile decorative pixel positions.
- The package may consume the public Genes development-session API once its
  reviewed release is pinned. Do not duplicate HXML watching, compiler-server
  ownership, candidate admission, publication, or recovery locally.
