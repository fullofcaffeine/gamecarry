# Project Instructions for AI Agents

This file provides instructions and context for AI coding agents working on this project.

## Haxe-first user interfaces and framework ownership

GameCarry's desktop application, mobile handoff application, and public web
landing page share product language, design tokens, icons, and semantic view
models. They do not need one universal component tree. Keep Electron/React DOM
and Expo/React Native composition native to each platform.

- Keep product flows, visual identity, navigation, responsive layout, and
  product components in GameCarry. Author React composition in Haxe when the
  typed surface supports it; CSS, images, fonts, and host configuration remain
  normal source assets.
- Keep JavaScript/TypeScript seams narrow and explicit. Do not retain product
  TSX only because a component generator emitted it. Port small owned pieces to
  Haxe or document an exact dependency-owned interop boundary.
- Start reusable-looking primitives in a GameCarry-local Haxe package. Extract
  a package such as `shadcnhx` only after a second real consumer proves the API.
  Preserve license, provenance, version, and compatibility evidence when
  tracking shadcn/ui; otherwise do not imply registry compatibility in the
  package name.
- Move only package-neutral compiler/framework gaps to Genes: JSX/import
  lowering, React server/client or hydration mechanics, declarations, source
  maps, and similar Haxe-to-JS/TS behavior. GameCarry styling, navigation,
  component copies, and app state do not belong in Genes.
- Treat shadcn/ui as inspectable reference code and an accessibility/token
  pattern, not an opaque runtime. Keep Radix or other npm primitives behind
  exact Haxe externs or facades.
- Keep the landing page and app shell as separate entries. Prefer build-time
  React pre-rendering for the initial no-account landing page unless a concrete
  requirement needs an always-on server.
- For substantial UI work: inspect the product flow, create desktop/mobile
  mockups, choose one direction, define semantic tokens and states, implement a
  small Haxe slice, then verify keyboard/focus, contrast, reduced motion,
  responsive layouts, strict generated TSX, and real browser/native behavior.
  Generated mockup images are references, not production screenshot slices.
- Use `verified`, `restored`, `sent`, `user-confirmed`, and `account-managed`
  precisely; they describe different product claims.

GameCarry Cloud is an optional paid storage provider, not a requirement for the
local-first product. Desktop/mobile may also use local or removable storage,
Dropbox, Google Drive, and later adapters through the same provider-neutral
engine contract. The signed-in web companion is limited to profile,
subscription/storage status, first-party cloud catalogs, receipts, and explicit
downloads; it must not claim browser-only local backup or restore authority.

Prefer immutable verified bundle publication and explicit catalog conflicts
over vague live-sync promises. Keep network wire types and codecs in versioned
Haxe contracts. Hono may be a thin Web-Standards host, but Hono/tRPC TypeScript
`typeof` inference is not the cross-platform protocol. Large bundles use scoped
object-storage transfer capabilities and verified finalization, not JSON RPC.

The accepted RPC experiment is product-local `packages/cloud-rpc-hx`, not a
reusable `hxrpc` framework. It uses official tRPC server/client 11.18.0 and Hono
4.12.33 for exactly `archive.catalog` and `archive.delete`. Haxe owns bounded
schemas, handlers, stable errors, descriptors, and its typed client; tRPC owns
its actual protocol/router/middleware/errors/cancellation/links; Hono owns host
security and request facts. One ordinary TypeScript file may create the eager
router and export `AppRouter = typeof appRouter` without duplicating contracts.

Every untrusted value enters through one audited `genes.ts.Unknown` boundary.
Broad `Dynamic`, `any`, `AnyRouter`, duplicate Zod schemas, private tRPC wire
code, batching, subscriptions/streaming, custom transformers, React Query,
archive-byte RPC, and speculative non-JS adapters are outside the proof. Reuse
`tink.core.Outcome`; do not combine `tink_web` and tRPC routing semantics in v1.
Use ordinary Hono HTTP with Haxe codecs/OpenAPI or `tink_web` if exact native
router types and classic declarations cannot be preserved honestly.

Reusable extraction waits for a second real production consumer, a completed
release cycle, one additive contract evolution, and a mechanical product-neutral
diff with no GameCarry or Hono policy. See
`docs/decisions/0007-product-local-trpc-proof.md` for the ordered proof and stop
criteria. The intended long-term destination is a separately reusable
Haxe-first `hxrpc` framework. Keep the local proof extraction-ready by separating
neutral seams from GameCarry contracts and Hono policy, but do not publish the
framework contract before the evidence gate is met.

The complete compiler-contribution, dependency-fork, convergence, and Beads
rules live in `AGENTS.md` and remain authoritative.

When that convergence rule calls for an Oracle review, use the globally
installed `$oracle-review` skill to prepare, check, track, and archive the
manual GPT-5.6 Pro request. See the
[public skill source](https://github.com/fullofcaffeine/caf-skills/tree/main/skills/oracle-review)
and [installation instructions](https://github.com/fullofcaffeine/caf-skills/blob/main/README.md#install).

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
