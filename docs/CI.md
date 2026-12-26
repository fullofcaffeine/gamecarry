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

A few of its checks compile against a private development source that is not on
GitHub. The hosted workflow, forks, and outside contributors use this command:

```sh
pnpm ci:verify:public
```

It reads the same script chains from `package.json` and removes only the checks
that need the private source. It builds the public packages once, so it does not
compare two clean builds. A green hosted run therefore does not replace the
complete local contract. Before a merge, a maintainer runs `pnpm ci:verify` and
records the exact command and result.

The main hosted job uses a macOS runner because the desktop tests start a real
Electron application, which needs a display session.

A second hosted job, **Windows storage**, runs the contract, engine, Minecraft
Bedrock, native helper, Node platform, and command-line tests on Windows.
Windows has other rules for links, folder flushes, locked files, and quotation
marks in a command. This job does not start the desktop app or a real game.

## Where the workflow meaning lives

[`caf/workflows/GameCarryVerification.hx`](../caf/workflows/GameCarryVerification.hx)
describes the stable verification topology with Cafetera's Test Strategy CML. It
contains 32 leaf lanes and one aggregate `ci:verify` gate. Each lane has a
stable identity, declared dependencies, one semantic selection, and a bounded
effect ceiling. The first lane has no dependency.

For example, the CML says that the formatting lane follows the secret scan. It
also says that the formatting lane can read files, start a bounded test-runner
process, and publish evidence:

```haxe
return
  <testLane
    suite={SuiteId}
    lane={FormatLane}
    laneKind={TestLaneKind.Check}
    owner={Owner}
    executionPosture={TestLaneExecutionPosture.Exclusive}
    runner="caf.capability.test-runner"
    action="caf.action.run-test-lane"
    evidenceProfile={EvidenceProfile}
    command="pnpm"
    hxml="format:check">
    <dependencyLaneRef>{SecretsLane}</dependencyLaneRef>
    <selection>pnpm:root:format:check</selection>
    <expectedEffect>caf.effect.process.spawn</expectedEffect>
    <expectedEffect>caf.effect.fs.read</expectedEffect>
    <expectedEffect>caf.effect.process.lifecycle.write</expectedEffect>
    <expectedEffect>caf.effect.artifact.write</expectedEffect>
    <adapter
      kind="caf.test-runner.node-script-compat"
      supported={false}
      reason={AdapterReason}
    />
    <provenance
      label="GameCarry verification CML"
      uri={SourceUri}
      role="caf.provenance.authored-by"
    />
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
proves that its current `&&` chains select the same 32 lanes in the same order.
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
4. deletes every declared generated-output directory and private build cache,
   regenerates everything twice, and compares every relative path, byte count,
   and SHA-256 digest;
5. runs the Haxe-authored contract goldens, provider-neutral fake storage tests,
   real local-filesystem provider tests, CLI runtime tests, and the
   Haxe-authored React proof in Playwright's pinned Chromium;
6. scans the workspace for high-confidence secret formats;
7. verifies repository formatting;
8. asks pnpm's registry audit for production vulnerabilities at high severity or
   above.

The determinism gate also regenerates the package-neutral Genes pressure fixture
and requires zero strict-TypeScript diagnostics on both passes.

## Where deterministic output ownership lives

`tools/check-determinism.mjs` owns the exact deletion list. Its
`privateBuildCaches` and `outputs` arrays are executable policy, so this guide
does not keep a second path-by-path copy that can become stale.

The current list covers generated output for the contracts, engine, Minecraft
Bedrock, native tree helper, cloud, Dropbox, Electron, React Native, Expo,
authentication, RPC, platform, CLI, Cafops, web, desktop, mobile, landing-page,
and package-neutral Genes fixtures. It also contains the native helper's two
private Cargo build caches.

Before you add an output directory, add it to the owning array in
`tools/check-determinism.mjs`. Do not place authored source in a listed
directory. The script intentionally leaves the second clean generation in place
so it can be inspected or executed. If a file differs between passes, the gate
reports the manifest mismatch instead of accepting whichever output happened to
be generated last.

## Lock and generated-output staleness

`pnpm install --frozen-lockfile` and `pnpm verify:lock` fail when a workspace
manifest and `pnpm-lock.yaml` disagree. Most transient outputs are ignored. Some
classic JavaScript parity artifacts are reviewed and committed. Neither form can
become a hidden stale prerequisite because the determinism command removes every
declared output before each clean generation pass.

## Security lanes

The local secret scanner is intentionally high-confidence and prints only the
rule and path, never the matched value. Hosted CI additionally runs Gitleaks
against complete Git history, with the same scripts as the local Git hooks; see
[Git hooks](GIT_HOOKS.md). The workflow uses read-only repository permissions
and pins every third-party action to a reviewed commit SHA.

The scanner skips `.genes/`. That directory is a disposable, generated cache of
the exact compiler dependencies selected by the reviewed lock files. Some
upstream test fixtures contain example certificates and private keys. GameCarry
source files remain in the scan, including tracked fixtures and configuration.

`pnpm audit:dependencies` uses the package registry and therefore requires
network access. A registry outage is an external CI failure, not permission to
silence or skip a reported high-severity production advisory.

## Individual commands

Use focused commands while developing, then finish with `pnpm ci:verify`, or
with `pnpm ci:verify:public` if you do not have the private source:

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

The [test trophy and platform conformance matrix](quality/TEST_PYRAMID.md)
explains which proof layer owns each product risk, which platform lanes are
current versus planned, the synthetic-fixture policy, and the minimum clean
gates required for each Bead/change type.
