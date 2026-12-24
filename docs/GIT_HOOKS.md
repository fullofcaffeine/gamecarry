# Git hooks

GameCarry is a public repository. A secret, a real game save or a private key
that reaches the remote must be treated as leaked. Two Git hooks check each
change on your machine before it leaves, and CI repeats the same checks.

## What runs

| When         | What is checked                                         |
| ------------ | ------------------------------------------------------- |
| `git commit` | The staged content.                                     |
| `git push`   | Every commit that the push sends.                       |
| CI           | Every commit of the history, and the current file tree. |

Each of them runs the same two scripts:

- `tools/hooks/scan-secrets.sh` runs
  [Gitleaks](https://github.com/gitleaks/gitleaks) with the rules in
  `.gitleaks.toml`: all default rules, and one GameCarry rule that refuses a
  home folder path with a real account name. Use a placeholder such as
  `/Users/example`. The output shows the rule and the file. It never shows the
  matched value.
- `tools/hooks/check-file-policy.mjs` refuses these files:
  - a file above 2 MiB;
  - a real game save or exported world (`level.dat`, `level.dat_old`,
    `*.mcworld`, `*.mcpack`, `*.mctemplate`, `*.gpb`, LevelDB files) outside the
    synthetic fixture folders in `config/hooks/synthetic-fixtures.txt`;
  - a `.env` file (`.env.example` is allowed);
  - a private key file (`*.pem`, `*.key`, `id_rsa` and similar names).

The hooks only check. They do not format, do not change a file and do not change
what is staged. They read the content that Git has stored, not the files in your
working folder, so an unstaged edit does not change the result.

The push hook checks the commits again. Thus a commit made with
`git commit --no-verify` is still stopped at `git push`.

## Install

`pnpm install` installs the hooks through the root `prepare` script. You can
also run the commands directly:

```sh
pnpm hooks:install   # set core.hooksPath for this clone
pnpm hooks:status    # show the state; change nothing
```

Install Gitleaks also. The pinned version is in `config/hooks/gitleaks.version`.

```sh
brew install gitleaks              # macOS
winget install Gitleaks.Gitleaks   # Windows
```

If Gitleaks is not installed, the hooks stop the commit or push and show these
commands. They do not continue without a scan.

The installer sets the Git setting `core.hooksPath` to the `.beads/hooks` folder
of the primary checkout. That folder already holds the Beads hooks. The
GameCarry checks are one marked block in `pre-commit` and `pre-push`, outside
the section that Beads manages, so Beads continues to work.

The installer:

- does nothing in CI and outside a Git checkout;
- does not replace a `core.hooksPath` that points to another folder. It tells
  you, and `pnpm hooks:install` fails. `pnpm install` only prints the warning.

### Linked worktrees

All linked worktrees share the Git configuration of the primary checkout, so one
installation serves all of them. The hook files come from the primary checkout.
The checks come from the worktree where you commit. If that worktree is on an
older branch that does not have `tools/hooks`, the hook uses the scripts and
rules of the primary checkout. An older branch is thus checked too.

## CI is the real stop

A local hook can be skipped or not installed. The `secret-scan` job in
`.github/workflows/ci.yml` cannot. It downloads the pinned Gitleaks release,
verifies its SHA-256 against `config/hooks/gitleaks.sha256` (copied from the
official release checksums), and runs the same scripts over all commits and the
current tree. It also runs the hook tests (`pnpm test:hooks`).

The job has a read-only token and uses no secrets. This is also true for a pull
request from a fork.

## Change a rule

- A safe example value that the scan reports: add a narrow exception to
  `.gitleaks.toml`, limited to the value and the folder. A `gitleaks:allow`
  comment in a file has no effect.
- A new folder for synthetic save fixtures: add it to
  `config/hooks/synthetic-fixtures.txt`.
- A new Gitleaks version: change `config/hooks/gitleaks.version` and copy the
  new checksums from the official release into `config/hooks/gitleaks.sha256`.

Each of these changes is visible in review.
