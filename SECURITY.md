# Security policy

GameCarry reads game data that people care about. Later versions will also write
into game installations. A security problem here can cause data loss, so reports
are welcome.

## Supported versions

GameCarry has no release yet. Security work applies to the `main` branch only.

## How to report a problem

Do not open a public issue, pull request, or discussion for a security problem.

Use GitHub private vulnerability reporting:

1. Open the **Security** tab of this repository.
2. Select **Report a vulnerability**.
3. Describe the problem and send the form.

Only the maintainers can read the report.

## What to include

- The commit or version that you used.
- The steps that show the problem, and the result that you expected.
- The smallest file or input that shows the problem.
- Your view of the possible effect, for example data loss or a file written
  outside the selected folder.

Do not include a real world, a real backup, a password, or an access token. Make
a small example with made-up data.

## What is in scope

- A crafted `.gpb` bundle or plugin file that reads or writes outside the folder
  that the user selected.
- A crafted archive that uses too much memory or disk space.
- A result that says `verified`, `restored`, or `published` when that is not
  true.
- A way for the desktop window to get file access or to run commands.
- A leak of credentials, private paths, or file names.
- A secret that is committed to this repository.

The [threat model](docs/threat-model/THREAT_MODEL.md) describes the risks that
the project already knows and the control that each risk needs.

## What to expect

The project is small and has no fixed response time yet. The maintainers will
reply in the private report and will agree a publication date with you before
they publish details.
