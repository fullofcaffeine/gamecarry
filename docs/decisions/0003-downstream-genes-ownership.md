# ADR 0003: Keep product policy downstream from Genes

- **Status:** Accepted
- **Date:** 2026-07-31
- **Decision owner:** GameCarry and Genes at their respective boundaries
- **Tracked by:** GameCarry/Genes Beads linked by the downstream fixture

## Context

GameCarry uses Genes to compile Haxe into strict TypeScript/JavaScript. Real
Node, Electron, Metro, React Native, and Expo integration will expose both
compiler defects and ordinary product/library adaptation needs.

Putting every downstream workaround into the compiler would make Genes depend on
one product. Keeping genuine compiler defects local would weaken all Genes
consumers and invite generated-file patches.

The **semantic owner** is the layer that has enough authoritative information to
define the behavior correctly. For example, GameCarry owns what counts as a safe
restore, while Genes owns how a typed Haxe call becomes TypeScript.

## Decision

GameCarry owns product semantics and product-local adapters. Genes owns generic
Haxe-to-JavaScript/TypeScript compilation and generic interop behavior.

A GameCarry observation becomes Genes work only when all of these are true:

1. a small package-neutral fixture reproduces it;
2. an accurate extern, facade, build configuration, or thin adapter cannot
   express the real contract;
3. the semantic owner is identifiable in Genes' typed architecture;
4. the fix preserves strict TypeScript, classic JavaScript behavior, imports,
   evaluation order, declarations, source maps, and compiler-server lifecycle as
   applicable; and
5. downstream consumption pins a reviewed merged Genes commit through Lix, the
   Haxe dependency manager used by this workspace.

Compiler changes occur in a dedicated Genes worktree and Bead under the live
Genes repository instructions. GameCarry never edits generated output, matches
diagnostic strings as semantics, or pins an unmerged compiler branch.

Product-specific Electron/Expo externs and safe facades begin in GameCarry. They
may move to a separate ecosystem package only after a second real consumer and
independent release need exist. Swift/Kotlin product modules never belong inside
the Genes compiler repository.

When a narrow Haxe JavaScript standard-library correction is needed by Genes,
prefer a reviewed Genes-owned platform overlay over forking and redistributing
the entire Haxe compiler. Parsing, typing, macro, inlining, DCE, or shared
cross-target defects still belong to Haxe itself.

## Why

This boundary makes GameCarry an honest compiler consumer while preserving a
small generic compiler. It also keeps responsibility inspectable: product rules
are not disguised as language semantics, and compiler defects are not hidden by
local casts or generated-file rewrites.

## Consequences

- Some fixes require coordinated Beads and two pull requests.
- GameCarry maintains exact Lix pins and downstream acceptance fixtures.
- Framework facades may remain product-local longer than a normal npm wrapper.
- A real compiler correction must pass Genes' broader validation, not only make
  GameCarry green.
- Dependency-specific defects use focused GameCarry-owned forks until the owner
  explicitly chooses to propose them upstream.

## Alternatives considered

### Put application code and fixtures in Genes

Rejected. It collapses compiler/product ownership and makes release coupling
unavoidable.

### Patch generated TypeScript

Rejected. Generated text is an artifact, not an authoritative semantic input;
patching it breaks determinism and source provenance.

### Publish framework packages immediately

Rejected. One product does not yet prove a stable ecosystem abstraction.

## Revisit when

- a second consumer proves that a product-local facade is generic and stable;
- Haxe or Genes changes ownership of a relevant compiler contract; or
- a proposed correction cannot satisfy the package-neutral fixture rule.
