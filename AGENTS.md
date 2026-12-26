# Agent Instructions

This project uses **bd** (Beads) for issue tracking. Run
`scripts/beads/bd.sh prime` for full workflow context.

GameCarry routes Beads through `scripts/beads/bd.sh`. Run
`scripts/beads/bd.sh check` before the first operation, then use that wrapper
for every command. Bare `bd` examples in generated guidance describe Beads
syntax; they do not override the reviewed-client route. Supporting design
documents, evidence, decision logs, and disposable scratch are allowed, while
Beads remains authoritative for task state and durable cross-agent memory.

> **Architecture in one line:** Issues live in a local Dolt database
> (`.beads/dolt/`); cross-machine sync uses `bd dolt push/pull` (a
> git-compatible protocol), stored under `refs/dolt/data` on your git
> remote — separate from `refs/heads/*` where your code lives.
> `.beads/issues.jsonl` is a passive export, not the wire protocol.
>
> See [SYNC_CONCEPTS.md](https://github.com/gastownhall/beads/blob/main/docs/SYNC_CONCEPTS.md)
> for the one-screen overview and anti-patterns (don't treat JSONL as the
> source of truth; don't `bd import` during normal operation; don't
> reach for third-party Dolt hosting before trying the default).

## Use the Caf description first

GameCarry describes its applications, environments, tools, and checks in
`caf/` (read `caf/README.md`). Before you build a new world, workflow, surface,
or tool, a simulated device or a test world included:

1. Find the existing piece in `caf/` and in Cafetera. Reuse it or extend it.
2. Write its description in `caf/` first, or record in the task why none
   applies. A description needs no runner.
3. If the pinned Cafetera (`tools/cafetera-contract/source.lock.json`) does not
   have the part, say so in the task and in the plan before you build a local
   replacement.
4. If a part is not specific to GameCarry, propose it to Cafetera through its
   coordinator before you build it here.
5. Put steps 1 to 4 in every brief that you give to a worker agent. A worker
   can miss each rule that its brief does not contain.

Public tests must still run with plain pnpm and Node. That limits the tests. It
does not remove step 2. An outside contributor without access to Cafetera can
skip steps 1 to 4 and say so in the pull request.

## Working on Genes from GameCarry

Genes is the Haxe-to-TypeScript/JavaScript compiler used by GameCarry. When a
GameCarry failure requires work in `../genes` or one of its linked worktrees,
the agent working on it must temporarily operate as a Genes contributor:

1. Before taking compiler actions, read the selected Genes worktree's complete
   root `AGENTS.md`, the closest scoped `AGENTS.md` for every area being changed,
   and the Genes architecture/testing documents those guides require.
2. Treat those live Genes instructions as authoritative for compiler
   architecture, fixtures, Beads, validation, commits, pull requests, review,
   and landing. Do not rely on a copied summary in this repository because the
   Genes rules can evolve.
3. Apply GameCarry's requirements below as an additional, stricter layer. They
   add downstream evidence and documentation expectations; they do not weaken
   or replace a Genes rule.

The GameCarry layer requires:

- Reduce every downstream failure to a framework-neutral Haxe/JavaScript/
  TypeScript construct. GameCarry, Tink, product schemas, generated paths, and
  diagnostic text must not become compiler recognition rules.
- Make Genes changes in a dedicated linked worktree and tracked Genes Bead.
  Keep GameCarry and Genes commits separate.
- Prefer immutable typed-AST plans and exact compiler identities. Do not repair
  generated files, infer types from emitted text, or hide failures with broad
  `Dynamic`, `Any`, `unknown`, `any`, unchecked casts, `skipLibCheck`, or
  `ts-nocheck`.
- Generated TypeScript should look like careful handwritten TypeScript.
  Prefer native TypeScript syntax when it expresses the exact proof; use a
  runtime identity helper such as `Register.unsafeCast<T>` only at a reviewed
  Haxe-accepted boundary that cannot be represented honestly by native syntax.
- Preserve classic JavaScript behavior, expression evaluation order, source
  maps, declaration quality, import planning, and cold/warm compiler-server
  behavior.
- Add a task-specific positive fixture and fail-closed negative controls, then
  run the relevant neighboring suites and the complete Genes `yarn test:ci`
  gate before downstream code relies on the change.
- Write nearby Why/What/How documentation and a standalone, newcomer-friendly
  pull-request description. Do not assume the reader followed this repository
  or earlier compiler PRs. Include the concrete Haxe input, incorrect/old
  TypeScript, corrected TypeScript, unchanged JavaScript when applicable,
  rationale, limitations, exact validation, and the line
  `Prepared by the GameCarry agent.`
- Use independent review for non-trivial compiler semantics. If the correct
  typed boundary remains ambiguous, stop and request a focused architecture
  review instead of implementing a clever string, name, position, or
  diagnostic-based workaround.
- Do not pin GameCarry to an unmerged Genes branch. After the Genes PR is
  reviewed, fully green, and merged, pin the authoritative merge commit through
  Lix, regenerate both the package-neutral pressure fixture and the real
  GameCarry target, and record the exact diagnostic/runtime delta.
- Treat Genes as the compiler distribution GameCarry installs and Haxe as its
  language/stdlib foundation. Do not fork and redistribute the complete Haxe
  compiler merely to change one target-specific standard-library module. First
  check whether Genes can own the correction through its reviewed
  `src/**/<Module>.<haxe-platform>.hx` overlay convention, such as
  `src/haxe/io/Bytes.js.hx`. The suffix names the active Haxe platform (`js`),
  not Genes' emitted file extension (`ts` or `js`).
- A Genes-owned copied stdlib module must remain framework-neutral and carry
  exact provenance: pinned Haxe revision and source hash, formatter-canonical
  hash, explicit allowed edits, automatic source and packaged-Lix selection,
  task-specific semantics, fail-closed controls, classic output parity,
  runtime, source-map, and compiler-server evidence. Reflaxe compilers provide
  the ownership precedent, but Genes should use Haxe's native platform-module
  lookup when it is sufficient instead of copying Reflaxe's custom `cross`
  bootstrap machinery.

If a defect belongs to Haxe, Tink, or another dependency instead of Genes, fix
it in that project's own isolated checkout and follow that repository's
engineering and validation rules. For Haxe, this means a compiler/upstream
change when the issue belongs to parsing, typing, macro APIs, inlining/DCE, or a
shared cross-target stdlib contract that cannot be represented safely in
Genes—not a full Haxe fork for a narrow Genes JavaScript-target overlay. Do not
add a GameCarry-local override merely to make the downstream check green.

## Escalate work that is no longer converging

Ordinary bounded bugs should be solved locally. Use Oracle only when the work
is genuinely critical and the problem or safe plan remains unusually hard or
materially undefined, competing paths are consequential and difficult to
reverse, implementation has stopped converging, or a critical plan/result needs
a higher-quality independent challenge. Oracle may clarify and plan before
implementation or review afterward; size, unfamiliarity, or generic extra
confidence alone are not enough. The `$oracle-review` skill presents the
slower, more thorough model as the **Oracle** facade agent.

An escalation is warranted when one or more of these conditions is concrete:

- the same change has been called ready and then reopened repeatedly by valid
  counterexamples;
- several edit/test/review cycles have exposed new variants without producing
  a stable invariant;
- the proposed fix needs type, ownership, evaluation-order, provenance, or
  lifecycle information that is no longer present in the authoritative input;
- the work has expanded across compiler phases or repositories and its elapsed
  effort is disproportionate to the original task;
- the remaining solution is architecturally ambiguous or is tempting the agent
  toward string-, name-, position-, diagnostic-, or snapshot-driven semantic
  rules; or
- independent reviewers disagree about the ownership or soundness of the fix.

When this happens:

1. Stop speculative implementation and preserve the exact failing state.
2. Tell the user plainly what is proven, what remains uncertain, and why an
   Oracle review would reduce risk or wasted iteration.
3. Invoke `$oracle-review` with the smallest reproductions,
   expected and actual behavior, full relevant repository snapshots when
   useful, the exact working diff and revision, tests already run, failed
   approaches, non-negotiable invariants, and precise questions. Add checksums
   and exclude credentials, generated dependencies, and unrelated private
   artifacts. Let caf-oracle own the request ledger, agent provenance, checked
   package, browser dispatch, recovery, response capture, disposition, and
   archive; do not maintain a parallel `/tmp/oracle` queue or manually upload
   and paste when the tool is available. If `$show-me-your-work` is active,
   record only the escalation decision, request identity/status, and reconciled
   outcome in its trail.
4. Do not resume the disputed implementation until the Oracle response arrives
   or the user explicitly chooses a smaller fallback.
5. Treat the response as design input, not authority: reconcile it with the
   live typed evidence, repository rules, focused tests, and complete required
   gates before landing anything.

Record the escalation and final disposition in the task's durable trail. This
rule is a convergence safeguard, not a reason to outsource routine debugging.

## GameCarry-maintained dependency forks

Third-party compatibility fixes are maintained in GameCarry-owned forks first.
This gives GameCarry a reviewable, reproducible dependency without publishing
work to another project's repository before we have explicitly decided to do
so.

- Create or reuse a fork under the GameCarry owner's GitHub account or
  organization. Keep the original project as a read-only `upstream` remote and
  the maintained fork as the write remote.
- Make each fix on a focused branch in an isolated checkout or worktree. Push
  only to the maintained fork; do not open an issue or pull request against the
  original repository unless the user explicitly authorizes that upstream
  submission at the time.
- Before review, compare the PR's base with the exact dependency release
  GameCarry currently consumes. A fork's default branch may have moved to a
  newer major or minor release. Do not disguise that upgrade by installing the
  newer source under the old Haxelib version number.
- Merge a focused PR into the maintained branch for the release GameCarry will
  actually consume. This may be the fork's default branch when its version
  matches, or a clearly named compatibility branch based on the exact upstream
  release. If the work intentionally upgrades the dependency, validate and
  document the upgrade separately from the compatibility fix.
- The fork PR must use the same newcomer-friendly Why/What/How documentation
  required for compiler work, including source and generated code examples
  when they explain the compatibility boundary.
- Review dependencies in order. When one fork PR relies on another, merge and
  pin the lower-level dependency first, update the dependent PR to that
  reviewed commit, and rerun its tests before merging it.
- Pin GameCarry through Lix to the reviewed merge commit on the maintained
  fork, not to an unmerged feature branch. Then regenerate the strict
  TypeScript fixture and run the relevant application/runtime checks before
  counting the diagnostic as fixed.
- After installing a higher-level fork, re-check every direct fork descriptor
  under `haxe_libraries/`. Lix may materialize the higher-level package's
  upstream dependency and replace a direct lower-level fork descriptor. The
  final checked-in descriptors must name every intended fork and exact merge
  SHA before validation begins.
- Record the original upstream base commit, upstream release number,
  maintained branch, authoritative merge commit, reason for the fork delta,
  exact downstream diagnostic/runtime change, and the command that verified
  it. This record makes it possible to reproduce the build and later decide
  whether to propose the patch upstream.
- Keep the patch suitable for a possible later upstream contribution: avoid
  GameCarry-specific names and behavior, preserve the dependency's own API and
  style, and retain its focused validation evidence.

## Haxe-first user interfaces and framework ownership

GameCarry has three related but distinct product surfaces: a desktop
application, a mobile handoff application, and a public web landing page. They
share product language, design tokens, icons, and semantic view models. They do
not need to share one universal component tree or one responsive page. Preserve
the native interaction model of Electron/React DOM and Expo/React Native even
when that means separate platform composition.

Use this ownership order for UI work:

1. **Keep product UI in GameCarry first.** Game flows, navigation, status copy,
   visual identity, responsive layout, and product-specific components belong
   here. Author React and React Native composition in Haxe wherever the typed
   surface supports it. CSS, fonts, images, and design-token files remain normal
   source assets; "Haxe-first" does not mean encoding every stylesheet or host
   configuration as Haxe.
2. **Keep JavaScript/TypeScript seams narrow and explicit.** A small host entry,
   Vite/Electron/Expo configuration file, or typed extern around an npm package
   is acceptable when the ecosystem owns that boundary. Do not write product
   TSX merely because a component generator emitted TSX. Port small owned
   components to Haxe or retain a documented interop seam when the dependency's
   runtime implementation must stay in JavaScript.
3. **Extract only after reuse is proven.** Begin reusable-looking React
   primitives in a GameCarry-local Haxe package. Consider a separate package
   such as `shadcnhx` only after a second real consumer proves a stable,
   product-neutral API. If it tracks shadcn/ui source or registry behavior,
   preserve licenses, upstream provenance, versions, and compatibility tests.
   If it merely borrows the open-code approach, choose a name that does not
   imply shadcn registry compatibility.
4. **Move only generic compiler/framework behavior to Genes.** JSX lowering,
   exact npm import projection, React server/client boundaries, hydration,
   declarations, source maps, and other package-neutral Haxe-to-JS/TS behavior
   can belong in Genes when a reduced fixture proves a gap. GameCarry colors,
   layouts, navigation, shadcn component copies, and application state never do.
   Use existing Genes facilities before filing work; do not create speculative
   compiler abstractions for a product design preference.

Treat shadcn/ui as open, inspectable reference code rather than an opaque UI
runtime. Reuse its accessible interaction patterns and semantic token approach
selectively, customize the result to GameCarry, and keep the final public Haxe
API understandable without requiring readers to know the generated TypeScript.
Radix or another npm primitive may stay behind an exact Haxe extern/facade.

The landing page and application shell must have separate entry points. The
initial no-account landing page should prefer build-time pre-rendered React over
an always-on SSR service unless a concrete product need requires a server. It
may share identity and primitives with the app, but it must not turn the app
workspace into a marketing page or make desktop/mobile operation depend on a
web server.

For substantial visual work, follow a reviewable sequence: inspect the product
flow, create representative desktop and mobile mockups, select one coherent
direction, define semantic tokens and states, implement the smallest Haxe
component slice, then verify narrow/tablet/desktop layouts and real interaction.
Image-generation outputs are design references, not production UI assets to be
sliced into screenshots. The implementation must remain semantic,
keyboard-accessible, high-contrast, reduced-motion aware, and testable as DOM or
native controls.

Every UI pull request must say which layer owns each new artifact and include
proportional evidence: strict generated TypeScript/TSX, focused output checks,
keyboard and focus behavior, responsive screenshots or browser assertions,
reduced-motion and contrast checks, and the relevant desktop/mobile runtime
path. Use precise product language: `verified`, `restored`, `sent`,
`user-confirmed`, and `account-managed` are different claims and must not be
used interchangeably.

## Optional cloud service and browser companion

GameCarry is local-first and must remain useful without a GameCarry account or
subscription. The paid GameCarry Cloud service is one optional storage provider
alongside user-selected local/removable storage, Dropbox, Google Drive, and
future adapters. Do not place account, billing, or first-party-cloud checks in
the backup engine's provider-neutral paths.

The signed-in browser product is a limited cloud companion. It may manage the
user profile, subscription/storage status, first-party cloud archive catalog,
verification receipts, and explicit downloads. It must not claim that a browser
can detect installed games or perform privileged local backup/restore. The
public landing page, signed-in companion, cloud API, database, and object store
are separate authorities even if one deployment hosts more than one of them.

Prefer immutable verified bundle publication and explicit catalog
reconciliation over vague "live sync" behavior. Upload completion is not
publication, publication is not verification, and download is not restore.
Never silently merge or overwrite a live game world because a remote version
changed. UI and APIs must expose conflicts and the exact receipt/state that is
known.

Keep the cross-platform network contract in versioned Haxe wire types and
codecs. A thin Hono server is an appropriate host adapter because it follows
Web-Standards request/response APIs, but Hono's or tRPC's TypeScript-only
`typeof` inference is not a durable protocol for Haxe-authored web, Electron,
Expo, or future non-JavaScript clients. Large `.gpb` bundles should travel
through scoped object-storage upload/download capabilities with size, digest,
expiry, authorization, and finalization checks—not as JSON RPC payloads.

The accepted RPC experiment is a bounded product-local proof in
`packages/cloud-rpc-hx`, not a reusable `hxrpc` framework. It uses the exact
official tRPC 11.18.0 server/client runtimes and Hono 4.13.26, defines only the
authenticated `archive.catalog` query and `archive.delete` mutation, and keeps
archive bytes in the separate scoped object-storage flow. Do not create a
standalone haxelib/repository, neutral manifest, macro DSL, private protocol,
or speculative non-JavaScript adapter for this proof.

Haxe owns the wire records, bounded schemas, handlers, stable application
errors, procedure descriptors, and typed Haxe client. Every untrusted value
enters through one audited `genes.ts.Unknown` boundary and is validated before
trusted code receives it; server output is validated before serialization.
tRPC owns its real router, middleware, Fetch protocol, errors, cancellation,
and client links. Hono owns only HTTP host concerns. One ordinary TypeScript
composition file may create the eager router value and export
`AppRouter = typeof appRouter`; it must not duplicate the contract.

The first compatibility claim is intentionally narrow: a genuine native tRPC
router for the declared Haxe query/mutation subset, default JSON, one auth
middleware, cancellation, `httpLink`, and native plus Haxe clients. Batching,
subscriptions/streaming, custom transformers, React Query, multipart/octet
streams, archive-byte RPC, alternate runtimes, and independent wire
compatibility are unsupported. Broad `Dynamic`, `any`, `AnyRouter`, duplicate
Zod/Standard Schema definitions, or a handwritten duplicate client interface
fail the proof.

Reuse `tink.core.Outcome` now; treat `tink_web`, `tink_json`, and
`tink_typecrawler` as precedent or later extraction candidates rather than a
second routing/transport authority. Fall back to ordinary versioned Hono HTTP
with Haxe codecs/OpenAPI or `tink_web` if exact Haxe checking, native
`AppRouter` inference, classic declarations, or official-runtime behavior
cannot be preserved without compiler/framework special cases.

Do not open reusable `hxrpc` extraction work until a real second production
consumer needs the same seams, the GameCarry surface has survived one release
cycle and one additive contract evolution, and a side-by-side diff proves that
extraction is mechanical and contains neither `gamecarry.*` nor Hono policy.
The long-term goal is to extract `hxrpc` as its own reusable Haxe-first RPC
framework once those gates are satisfied. Architect the product-local proof for
that future by keeping product contracts, neutral schema/procedure seams,
official-runtime adapters, and Hono policy visibly separate, without publishing
an abstraction before repeated use proves it.

The full decision, ordered proof slices, and stop criteria are in
`docs/decisions/0007-product-local-trpc-proof.md`.

## Push and merge without waiting for the owner

The owner decided on 2026-12-24 that a push or merge does not wait for owner
approval. An independent review is the gate. This section is GameCarry's
explicit opt-in to the **Team-maintainer** profile in the Beads block below, for
Git branches and pull requests in this repository. It does not include Beads
remote sync.

1. Work on a branch in a linked worktree. Do not push directly to `main`.
2. Push the branch and open a pull request without asking.
3. Get one independent review of the exact commit from Carbon or Fable. The
   reviewer must not be the author. A later code change needs a new review of
   that change.
4. Merge your own pull request when the review accepts it and all checks are
   green. This means every check that CI defines for the commit. A red, missing,
   or skipped check is not green.
5. Never force-push a shared branch, use an administrator bypass, or weaken a
   check to make it pass.

This rule does not cover a release, a publication, a deployment, spending,
credentials, a change of who can see a repository, or deletion of work that you
did not create. Ask the owner first for those.

Cafetera has a similar rule in
`caf:agentspec:rule:dependency-integration-lifecycle`, but it covers only the
repositories that Cafetera marks as owner-maintained. GameCarry is not marked
yet. When GameCarry can inherit a rule from Cafetera, replace this section with
a reference to it.

## Git hooks for the public repository

`pnpm install` (or `pnpm hooks:install`) turns on the tracked hooks. At commit
and at push they run a redacted Gitleaks secret scan and a file policy that
refuses real game saves, `.env` files, private key files and files above 2 MiB.
The hooks only check; they change nothing. CI runs the same scripts over the
full history and is the check that cannot be skipped. Do not bypass a finding:
remove the value, or add a narrow reviewed exception. Details:
`docs/GIT_HOOKS.md`.

## Quick Reference

```bash
bd ready              # Find available work
bd show <id>          # View issue details
bd update <id> --claim  # Claim work atomically
bd close <id>         # Complete work
bd dolt push          # Push beads data to remote
```

## Non-Interactive Shell Commands

**ALWAYS use non-interactive flags** with file operations to avoid hanging on confirmation prompts.

Shell commands like `cp`, `mv`, and `rm` may be aliased to include `-i` (interactive) mode on some systems, causing the agent to hang indefinitely waiting for y/n input.

**Use these forms instead:**
```bash
# Force overwrite without prompting
cp -f source dest           # NOT: cp source dest
mv -f source dest           # NOT: mv source dest
rm -f file                  # NOT: rm file

# For recursive operations
rm -rf directory            # NOT: rm -r directory
cp -rf source dest          # NOT: cp -r source dest
```

**Other commands that may prompt:**
- `scp` - use `-o BatchMode=yes` for non-interactive
- `ssh` - use `-o BatchMode=yes` to fail instead of prompting
- `apt-get` - use `-y` flag
- `brew` - use `HOMEBREW_NO_AUTO_UPDATE=1` env var

<!-- BEGIN BEADS INTEGRATION v:1 profile:minimal hash:6cd5cc61 -->
## Beads Issue Tracker

This project uses **bd (beads)** for issue tracking. Run `bd prime` to see full workflow context and commands.

### Quick Reference

```bash
bd ready              # Find available work
bd show <id>          # View issue details
bd update <id> --claim  # Claim work
bd close <id>         # Complete work
```

### Rules

- Use `bd` for ALL task tracking — do NOT use TodoWrite, TaskCreate, or markdown TODO lists
- Run `bd prime` for detailed command reference and session close protocol
- Use `bd remember` for persistent knowledge — do NOT use MEMORY.md files

**Architecture in one line:** issues live in a local Dolt DB; sync uses `refs/dolt/data` on your git remote; `.beads/issues.jsonl` is a passive export. See https://github.com/gastownhall/beads/blob/main/docs/SYNC_CONCEPTS.md for details and anti-patterns.

## Agent Context Profiles

The managed Beads block is task-tracking guidance, not permission to override repository, user, or orchestrator instructions.

- **Conservative (default)**: Use `bd` for task tracking. Do not run git commits, git pushes, or Dolt remote sync unless explicitly asked. At handoff, report changed files, validation, and suggested next commands.
- **Minimal**: Keep tool instruction files as pointers to `bd prime`; use the same conservative git policy unless active instructions say otherwise.
- **Team-maintainer**: Only when the repository explicitly opts in, agents may close beads, run quality gates, commit, and push as part of session close. A current "do not commit" or "do not push" instruction still wins.

## Session Completion

This protocol applies when ending a Beads implementation workflow. It is subordinate to explicit user, repository, and orchestrator instructions.

1. **File issues for remaining work** - Create beads for anything that needs follow-up
2. **Run quality gates** (if code changed) - Tests, linters, builds
3. **Update issue status** - Close finished work, update in-progress items
4. **Handle git/sync by active profile**:
   ```bash
   # Conservative/minimal/default: report status and proposed commands; wait for approval.
   git status

   # Team-maintainer opt-in only, unless current instructions forbid it:
   git pull --rebase
   git push
   git status
   ```
5. **Hand off** - Summarize changes, validation, issue status, and any blocked sync/commit/push step

**Critical rules:**
- Explicit user or orchestrator instructions override this Beads block.
- Do not commit or push without clear authority from the active profile or the current user request.
- If a required sync or push is blocked, stop and report the exact command and error.
<!-- END BEADS INTEGRATION -->

<!-- BEGIN BEADS CODEX SETUP: generated by bd setup codex -->
## Beads Issue Tracker

Use Beads (`bd`) for durable task tracking in repositories that include it. Use the `beads` skill at `.agents/skills/beads/SKILL.md` (project install) or `~/.agents/skills/beads/SKILL.md` (global install) for Beads workflow guidance, then use the `bd` CLI for issue operations.

### Quick Reference

```bash
bd ready                # Find available work
bd show <id>            # View issue details
bd update <id> --claim  # Claim work
bd close <id>           # Complete work
bd prime                # Refresh Beads context
```

### Rules

- Use `bd` for all task tracking; do not create markdown TODO lists.
- Run `bd prime` when Beads context is missing or stale. Codex 0.129.0+ can load Beads context automatically through native hooks; use `/hooks` to inspect or toggle them.
- Keep persistent cross-agent project memory in Beads via `bd remember`.
  Supporting design/evidence documents and disposable scratch are allowed; do
  not maintain a parallel `MEMORY.md` authority.

**Architecture in one line:** issues live in a local Dolt DB; sync uses `refs/dolt/data` on your git remote; `.beads/issues.jsonl` is a passive export. See https://github.com/gastownhall/beads/blob/main/docs/SYNC_CONCEPTS.md for details and anti-patterns.
<!-- END BEADS CODEX SETUP -->

<!-- BEGIN @genes-ts/tooling:agent-guidance -->
<!-- genes-agent-guidance-version: 1 -->
## Genes development workflow

This project uses Genes to generate TypeScript or JavaScript from typed Haxe.
Use the project commands and settings that the repository documents.

### Keep these owners separate

- Haxe and Genes read authored Haxe and create one complete candidate tree.
- Genes tooling serializes builds and protects the last accepted public tree.
- The host validates candidates and owns framework commands, diagnostics, and server behavior.

Do not make generated files the source of truth. Do not repair a failed build
by editing a candidate or the public generated tree.

### Use this safe development loop

1. Edit authored Haxe, configuration, or other declared inputs.
2. Wait for a structured Genes event that identifies the observed revision.
3. Use `inspect()` to read the current lifecycle state.
4. Use `firstAccepted` before you start a service that needs generated files.
5. Use `waitForIdle()` before tests or tools read the newest accepted generation.
6. Treat an accepted-generation event as the publication barrier.

A failed revision does not erase the last accepted generation. Fix the authored
input and wait for a later accepted generation. Do not infer success from a
delay, a log line, or the presence of one generated file.

### Verify production work

Run the repository's documented production build, validator, and test gates.
A development-session event is not a substitute for those gates. Record the
accepted generation, source revision, and manifest digest when automation needs
an exact handoff.

For the public API and event contract, read the
[Genes tooling guide](https://github.com/fullofcaffeine/genes-ts/blob/main/tooling/README.md)
and the
[DevelopmentSession v1 contract](https://github.com/fullofcaffeine/genes-ts/blob/main/tooling/development-session/v1/README.md).
<!-- END @genes-ts/tooling:agent-guidance -->
