# Contributing to GameCarry

Thank you for your interest. GameCarry is in early development, and its design
changes quickly. This page tells you how to help without lost work.

## Before you start

- For a bug, open an issue with the steps that show it.
- For a new feature or a large change, open an issue first and wait for a reply.
  Much of the design is fixed in
  [the decision records](docs/decisions/README.md), and a change that conflicts
  with them cannot be merged.
- For a security problem, do not open an issue. Obey [SECURITY.md](SECURITY.md).

## Build limit at the moment

Two dependencies are in private repositories at the moment. As a result, a
person outside the project cannot complete `pnpm install` yet. The
[README](README.md#build-and-test) has the current state. Until this changes,
documentation fixes, bug reports, and design feedback are the most useful
contributions.

## Set up and check

[The development guide](docs/DEVELOPMENT.md) gives the tools and the commands.
Before you open a pull request, run:

```sh
pnpm ci:verify
```

If the complete command is too slow for a small change, run these checks and the
tests of the package that you changed. Say in the pull request which commands
you ran.

```sh
pnpm format:check
pnpm test:secrets
pnpm verify:checksums
```

## Rules for a change

- **No real game data.** Do not add Minecraft game files, art, or a real world.
  Tests use small made-up data.
- **No private data.** Do not add home-folder paths, user names, tokens, or
  e-mail addresses.
- **Do not edit generated files.** Most code is written in Haxe and compiled to
  TypeScript. Change the Haxe source, then build again.
- **No false success.** A result must say exactly what is known. If the code
  cannot prove that a step completed, it must not report that it completed.
- **Tests come with the change.** Add a test that fails without your change, and
  a test for the unsafe input that the code must reject.
- **Explain the change for a new reader.** Say what did not work before, what
  works now, and how you checked it.
- **Use Conventional Commits** for commit subjects, for example
  `fix(engine): reject duplicate archive names`.

The maintainers track tasks with a tool named Beads. You do not need it for a
contribution. If you use an AI coding agent, make it read
[`AGENTS.md`](AGENTS.md) first.

## License of contributions

GameCarry is licensed under the GNU General Public License, version 3 only
(`GPL-3.0-only`). When you send a contribution, you agree that it has the same
license, and you confirm that you have the right to send it.

Third-party code must keep its own license and copyright notices.
