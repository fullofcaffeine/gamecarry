# Cafetera compatibility proof

This fixture answers one deliberately small question: can GameCarry compile the
exact Cafetera contracts selected for the first Cafops proof?

It does not claim that Cafops is implemented, that an adapter ran, or that a
machine was changed. It checks public Haxe types and prints a deterministic
schema inventory.

## Authority boundary

`source.lock.json` is the durable selection. It records the exact Git commit,
Git tree, Haxe version, and expected fixture digest. It contains no checkout
path.

The verifier needs a local Git repository containing the selected commit. That
repository is only a machine-local object lookup. By default it uses the sibling
`../cafetera` checkout; set `CAFETERA_SOURCE_REPOSITORY` to use another local or
bare repository.

A dirty lookup worktree is allowed deliberately. The verifier resolves and
exports the exact locked Git object, so modified and untracked working-tree
files cannot enter the proof. Before extraction it inventories the committed
tree and rejects symlinks, submodules, special modes, unsafe paths, non-NFC
names, and portable case collisions. After extraction it checks every regular
file's Git blob ID and executable mode against that inventory.

The lock itself is closed canonical JSON. Unknown or duplicate keys, alternate
spellings, path-bearing additions, and malformed values fail before source
selection.

## Run it

```bash
pnpm test:cafetera-contract
```

The command first runs negative controls for malformed locks and unsafe Git tree
entries. It then performs two cold Haxe interpreter compilations and requires
their canonical output to match the digest in the lock. It fails before
compilation if the commit, tree, extracted manifest, or Haxe version differs.

The fixture emits the actual fields of selected record types and the public
signatures of selected schema/codec classes. A renamed `Action` field or changed
codec signature therefore changes the proof. The digest also binds the ordered
classpath list and the verifier, negative tests, inventory, macro, and fixture
source—not only the compiler's stdout.

`surface-inventory.json` separately records which selected-revision surfaces are
implemented, narrow or no-effect only, documentation-mismatched, docs-only, or
absent. This keeps a compiled schema distinct from a native adapter or completed
operations framework.

The fixture covers:

- Caf action, artifact, and receipt envelopes;
- workspace/source locks and local source bindings;
- the pure effect-policy evaluator;
- bounded CML-HX inline markup for schema-owned tags;
- tool and devbox schemas;
- Cafops toolset-intent, authority, and plan-bundle contracts;
- the bounded process runtime port;
- AgentSpec, Test Strategy, and test-run contracts;
- generated-artifact lineage; and
- repository-relative materialization plans.

The test intentionally does not reuse Cafetera's application-public-action
planner for deployment. GameCarry needs a product-local operations planner whose
input is the future typed GameCarry change plan.

On 2026-12-24 the fixture stopped covering infra profile, provider binding,
action-host, operations-intent, Craft convention profile, and Cafops preview
contracts. Those modules were removed upstream in current Cafetera, and
GameCarry no longer uses them. That change kept the old locked revision.

A second change on the same day moved the lock from `8247c4944ddf` to
`e6168e8a4c9c`. The fixture covers the same contracts. Its digest changed
because Cafetera moved source folders and changed three public shapes. The
2026-12-24 pin amendment of `docs/decisions/0008-gamecarry-ops-dogfood.md` lists
each change.

At the new revision the operations application first failed the strict
TypeScript check in the generated `EReg.ts`. On 2026-12-26 the Genes pin moved
from `c9a406bd4c93` to `5993901f3456`, which has the correction. The Genes move
did not change this fixture, because the fixture runs in the Haxe interpreter.
The same amendment lists the generated differences and the commands that
verified them.

## Cafetera source folders

Cafetera keeps its Haxe source in many folders. A Haxe compile must name each
folder that it reads. `source.mjs` exports the one list, `cafeteraClassPaths`,
and the helper `cafeteraClassPathArgs`. This fixture,
`packages/gamecarry-ops-hx` and `apps/gamecarry-ops` all use them.

Cafetera has no list of these folders for consumers. When a later revision moves
a module, Haxe reports `Type not found`. Find the type in the new tree, then
edit the list in `source.mjs` and the paths in `surface-inventory.json`.

The list does not contain `modules/system/simulation/src`, because GameCarry has
no simulation declaration yet. That one folder is sufficient to compile
`caf.system.simulation`.

This is API compatibility evidence. Cafetera's own tests remain authoritative
for codec, planner, evaluator, and conformance behavior; GameCarry does not copy
those suites into this repository.
