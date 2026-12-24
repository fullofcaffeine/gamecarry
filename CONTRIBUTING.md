# Contributing to GameCarry

Thank you for your interest. GameCarry is in early development, and its design
changes quickly. This page tells you how to help without lost work.

## What is welcome now

Issues, documentation feedback, and design ideas are welcome. Code contributions
wait until the project has a contributor agreement.

- For a bug, open an issue with the steps that show it.
- For a design idea, read [the decision records](docs/decisions/README.md)
  first. Much of the design is fixed there.
- To propose another game, open an issue that says where the game keeps its
  saves.
- For a security problem, do not open an issue. Obey [SECURITY.md](SECURITY.md).

## Build limit at the moment

A person outside the project cannot complete `pnpm install` yet. The
[README](README.md#build-and-test) gives the reason and the current state.

## Set up and check

[The development guide](docs/DEVELOPMENT.md) gives the tools and the commands.
The maintainers run this command before each pull request:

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

- **No real game data.** Do not add files or art from any game, or a real world
  or save. Tests use small made-up data.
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

The maintainers track tasks with a tool named Beads. You do not need it to open
an issue. If you use an AI coding agent, make it read [`AGENTS.md`](AGENTS.md)
first.

## License

GameCarry is licensed under the GNU General Public License, version 3 only
(`GPL-3.0-only`). Third-party code keeps its own license and copyright notices.
See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
