#!/usr/bin/env sh
# Scan Git content for secrets with Gitleaks. The matched value is never shown.
#
# Why: GameCarry is a public repository. A secret that reaches the remote must
# be treated as leaked, so the same scan runs at commit, at push and in CI.
#
# Usage:
#   scan-secrets.sh --staged             the staged changes (pre-commit)
#   scan-secrets.sh --range <revisions>  commits named by `git log` arguments,
#                                        for example `main..HEAD` (pre-push)
#   scan-secrets.sh --history            every commit of every ref (CI)
#
# --range and --history scan the changes of each commit, also of a merge
# commit, and the commit messages.
#
# Rules: .gitleaks.toml next to this script's repository root. This script
# reads the staged content or the commits. It does not read the working tree
# and it changes nothing.
set -eu

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
policy_root=$(CDPATH= cd -- "$script_dir/../.." && pwd)
pinned=$(tr -d '[:space:]' < "$policy_root/config/hooks/gitleaks.version")

mode=${1:-}
[ $# -gt 0 ] && shift

if ! command -v gitleaks >/dev/null 2>&1; then
  cat >&2 <<MESSAGE
gamecarry-hooks: gitleaks is not installed, so the secret scan cannot run.
The commit or push is stopped because an unscanned change must not continue.
Install gitleaks $pinned, then try again:
  macOS:    brew install gitleaks
  Windows:  winget install Gitleaks.Gitleaks
  Others:   https://github.com/gitleaks/gitleaks/releases/tag/v$pinned
MESSAGE
  exit 1
fi

installed=$(gitleaks version 2>/dev/null | tr -d '[:space:]' | sed 's/^v//')
if [ "$installed" != "$pinned" ]; then
  if [ -n "${CI:-}" ]; then
    echo >&2 "gamecarry-hooks: gitleaks $installed is installed, but CI must use the pinned version $pinned."
    exit 1
  fi
  echo >&2 "gamecarry-hooks: warning: gitleaks $installed is installed; CI uses $pinned and can report different findings."
fi

# --redact hides every matched value. --ignore-gitleaks-allow stops a
# `gitleaks:allow` comment in a file from hiding a finding; exceptions belong
# in .gitleaks.toml, where a reviewer sees them.
#
# Gitleaks exits with 0 when the `git log` that it starts fails, and then it
# has scanned nothing. Its log is therefore kept and an error line in it
# counts as a failure.
status=0
log=$(mktemp "${TMPDIR:-/tmp}/gamecarry-scan.XXXXXX")
trap 'rm -f "$log"' EXIT
gitleaks_with_rules() {
  gitleaks "$@" --redact --no-banner --no-color --verbose \
    --ignore-gitleaks-allow --config "$policy_root/.gitleaks.toml"
}
# Show the log of the last scan and count an error line as a failure.
report() {
  cat "$log" >&2
  if grep -Eq '^[0-9:]+[AP]M (ERR|FTL) ' "$log"; then status=1; fi
}
run_gitleaks() {
  gitleaks_with_rules "$@" > "$log" 2>&1 || status=$?
  report
}

# Scan the commits that the given `git log` revisions select.
scan_commits() {
  # Gitleaks splits its --log-opts value at each space, so an argument with a
  # space would become other arguments.
  for argument in "$@"; do
    case "$argument" in
      *[[:space:]]*)
        echo >&2 "gamecarry-hooks: a revision argument contains a space; the scan cannot run."
        exit 1
        ;;
    esac
  done
  # Fail closed if Git cannot read the revisions.
  if ! git rev-list --quiet "$@" 2>/dev/null; then
    echo >&2 "gamecarry-hooks: Git cannot read the revisions '$*'; the scan cannot run."
    exit 1
  fi
  # -m makes `git log` show what a merge commit itself changed. Without it a
  # secret that exists only in a merge commit is not scanned.
  run_gitleaks git --log-opts="-m $*" .
  if [ "$status" -eq 0 ]; then
    echo >&2 "gamecarry-hooks: scanning the commit messages"
    git log --format=%B "$@" | gitleaks_with_rules stdin > "$log" 2>&1 || status=$?
    report
  fi
}

cd "$(git rev-parse --show-toplevel)"

case "$mode" in
  --staged)
    run_gitleaks git --pre-commit --staged .
    ;;
  --range)
    if [ $# -eq 0 ]; then
      echo >&2 "gamecarry-hooks: --range needs revisions, for example main..HEAD"
      exit 2
    fi
    scan_commits "$@"
    ;;
  --history)
    scan_commits --all
    ;;
  *)
    echo >&2 "usage: scan-secrets.sh --staged | --range <revisions> | --history"
    exit 2
    ;;
esac

if [ "$status" -ne 0 ]; then
  cat >&2 <<'MESSAGE'
gamecarry-hooks: the secret scan found a problem (see the rule and file above;
a finding without a file is in a commit message).
Remove the value from the change. If the value was real, revoke it now.
If it is a safe example, add a narrow exception to .gitleaks.toml.
MESSAGE
  exit 1
fi
