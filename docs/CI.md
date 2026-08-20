# Clean-build and CI contract

GameCarry treats generated TypeScript and JavaScript as build products. Haxe
source, configuration, golden JSON, the pnpm lockfile, and Lix descriptors are
the inputs. A fresh checkout must not need an untracked `src-gen` or `dist`
directory left by a previous developer.

## One local command

Run the main local verification contract:

```sh
pnpm install --frozen-lockfile
pnpm ci:verify
```

Private-repository GitHub jobs are not acceptance evidence for this project. Run
the complete contract locally and record the exact command and result.

## Where the workflow meaning lives

[`caf/workflows/GameCarryVerification.hx`](../caf/workflows/GameCarryVerification.hx)
describes the stable verification topology with Cafetera's Test Strategy CML. It
contains 20 leaf lanes and one aggregate `ci:verify` gate. Each lane has a
stable identity, one dependency, one semantic selection, and a bounded effect
ceiling.

For example, the CML says that the formatting lane follows the secret scan. It
also says that the formatting lane can read files, start a bounded test-runner
process, and publish evidence:

```haxe
return
  <testLane
    lane="caf:test-lane:gamecarry:format-check"
    evidenceProfile="action-backed-run-v1"
    command="pnpm"
    hxml="format:check">
    <dependencyLaneRef>
      caf:test-lane:gamecarry:test-secrets
    </dependencyLaneRef>
    <selection>pnpm:root:format:check</selection>
    <expectedEffect>caf.effect.process.spawn</expectedEffect>
    <expectedEffect>caf.effect.fs.read</expectedEffect>
    <expectedEffect>caf.effect.artifact.write</expectedEffect>
  </testLane>;
```

The `command` and `hxml` fields are closed Test Strategy labels. They are not a
shell script or permission to run a process. The future native runner will own
the exact executable path, arguments, working directory, environment, process
lifecycle, output, and exit status.

The evidence profile adds seven closed requirements. They cover process
lifecycle, three bounded streams, effect observations, artifact-set commit, and
terminal receipt commit. A declaration of these requirements is not evidence.

GameCarry now compiles Caf's version-2 run Action for the real checksum lane.
The consumer fixture validates four native-observation shapes:

- a clean process exit with no semantic pass claim;
- a process that did not start;
- a requested cancellation followed by an observed signal; and
- an attempt whose child state is still uncertain.

The fixture does not start those processes. It proves that GameCarry can supply
typed facts to Caf's generic contract without adding product fields to Caf.
Every adapter remains unsupported until native execution and durable commits
produce the complete required evidence.

The root `package.json` remains a compatibility launcher. A bounded parity check
proves that its current `&&` chains select the same 20 lanes in the same order.
The check rejects an unknown native command instead of guessing its meaning.
This bridge can be removed after an action-backed Caf runner executes the CML
plan directly.

The compiled CML can produce a dependency-first plan and a rebuildable graph.
Neither projection runs a check or proves that it passed. GameCarry's AgentSpec
policy points to `caf:test-lane:gamecarry:ci-verify`. It does not copy or
redefine the lane topology. Search, VFS, headless, and graph views remain
derived navigation over the same declarations and admitted evidence.

`ci:verify` performs these gates:

1. verifies the reviewed bootstrap-file checksums;
2. proves the pnpm lockfile is current without running install scripts again;
3. checks Node, pnpm, Haxe, Lix, Genes, TypeScript, and maintained-fork pins;
4. deletes only the declared ignored build directories, regenerates everything
   twice, and compares every relative path, byte count, and SHA-256 digest;
5. runs the Haxe-authored contract goldens, provider-neutral fake storage tests,
   real local-filesystem provider tests, CLI runtime tests, and the
   Haxe-authored React proof in Playwright's pinned Chromium;
6. scans the workspace for high-confidence secret formats;
7. verifies repository formatting;
8. asks pnpm's registry audit for production vulnerabilities at high severity or
   above.

The determinism gate also regenerates the package-neutral Genes pressure fixture
and requires zero strict-TypeScript diagnostics on both passes.

## What the determinism command deletes

`pnpm test:determinism` removes and recreates exactly these ignored build
products:

```text
packages/contracts-hx/src-gen
packages/contracts-hx/dist
packages/cloud-core-hx/src-gen
packages/cloud-core-hx/dist
packages/storage-dropbox-hx/src-gen
packages/storage-dropbox-hx/dist
packages/cloud-auth-hx/src-gen
packages/cloud-auth-hx/dist
packages/cloud-auth-better-auth/src-gen
packages/cloud-auth-better-auth/dist
packages/platform-node/src-gen
packages/platform-node/dist
apps/cli/src-gen
apps/cli/dist
apps/web-react-proof/src-gen
apps/web-react-proof/dist
fixtures/genes/tink-cli/src-gen
```

Do not place authored source in those directories. The script intentionally
leaves the second clean generation in place so it can be inspected or executed.
If a file differs between passes, the gate reports the manifest mismatch rather
than accepting whichever output happened to be generated last.

## Lock and generated-output staleness

`pnpm install --frozen-lockfile` and `pnpm verify:lock` fail when a workspace
manifest and `pnpm-lock.yaml` disagree. Generated outputs are ignored rather
than committed, so they cannot become a hidden source prerequisite: CI begins
without them, and the determinism command removes any local stale copy before
each pass.

## Security lanes

The local secret scanner is intentionally high-confidence and prints only the
rule and path, never the matched value. Hosted CI additionally runs Gitleaks
against complete Git history. The workflow uses read-only repository permissions
and pins every third-party action to a reviewed commit SHA.

The scanner skips `.genes/`. That directory is a disposable, generated cache of
the exact compiler dependencies selected by the reviewed lock files. Some
upstream test fixtures contain example certificates and private keys. GameCarry
source files remain in the scan, including tracked fixtures and configuration.

`pnpm audit:dependencies` uses the package registry and therefore requires
network access. A registry outage is an external CI failure, not permission to
silence or skip a reported high-severity production advisory.

## Individual commands

Use focused commands while developing, then finish with `pnpm ci:verify`:

```sh
pnpm build
pnpm test
pnpm test:contracts
pnpm test:auth
pnpm test:auth:better-auth
pnpm test:storage
pnpm test:native-tree-helper
pnpm test:strict-diagnostics
pnpm test:determinism
pnpm test:secrets
pnpm toolchain:check
pnpm format:check
pnpm audit:dependencies
```

The browser proof requires Playwright's Chromium revision. Hosted CI installs it
explicitly. A new local checkout should do the same once after `pnpm install`:

```sh
pnpm --filter @gamecarry/web-react-proof exec playwright install chromium
```

The [test pyramid and platform conformance matrix](quality/TEST_PYRAMID.md)
explains which proof layer owns each product risk, which platform lanes are
current versus planned, the synthetic-fixture policy, and the minimum clean
gates required for each Bead/change type.
