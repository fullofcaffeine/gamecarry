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

## Set up and check

[The development guide](docs/DEVELOPMENT.md) gives the tools and the commands.
Run this command before you propose a change:

```sh
pnpm ci:verify:public
```

It runs every check that needs only public code. Install the browser from
[the README](README.md#build-and-test) first. The hosted CI runs the same
command. The maintainers also run `pnpm ci:verify`, which contains a few more
checks. Those checks compile against a private development source, so they stop
with an error on your machine. `pnpm build` and `pnpm test` have the same limit.

If the command is too slow for a small change, run these checks and the tests of
the package that you changed. Say in the pull request which commands you ran.

```sh
pnpm format:check
pnpm test:secrets
pnpm verify:checksums
```

`pnpm install` also turns on Git hooks for this clone. They need Gitleaks to
scan each commit for secrets. [The Git hooks guide](docs/GIT_HOOKS.md) says how
to install it.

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
an issue, commit, or push. Without it, the Git hooks print that they skip Beads
and still run the secret scan and the file policy. If you use an AI coding
agent, make it read [`AGENTS.md`](AGENTS.md) first.

## License

GameCarry is licensed under the GNU General Public License, version 3 only
(`GPL-3.0-only`). Third-party code keeps its own license and copyright notices.
See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
