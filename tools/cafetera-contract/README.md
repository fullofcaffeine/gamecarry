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
repository is only a machine-local binding. By default it uses the sibling
`../cafetera` checkout; set `CAFETERA_SOURCE_REPOSITORY` to use another local
repository. The verifier exports the pinned commit into a temporary directory,
so unrelated edits in the local checkout cannot enter the proof.

## Run it

```bash
pnpm test:cafetera-contract
```

The command performs two cold Haxe interpreter compilations and requires their
canonical output to match the digest in the lock. It fails before compilation if
the commit, tree, or Haxe version differs.

The fixture covers:

- Caf action, artifact, and receipt envelopes;
- workspace/source locks and local source bindings;
- infra profile and provider-binding schemas;
- action-host descriptors and the pure effect-policy evaluator;
- deploy, health, rollback, build, tool, and devbox schemas;
- generated-artifact lineage; and
- repository-relative materialization plans.

The test intentionally does not reuse Cafetera's application-public-action
planner for deployment. GameCarry needs a product-local operations planner whose
input is the future typed GameCarry change plan.
