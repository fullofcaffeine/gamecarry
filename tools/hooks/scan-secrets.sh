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
#   scan-secrets.sh --history            every commit of every local ref (CI)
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
run_gitleaks() {
  gitleaks git --redact --no-banner --no-color --verbose \
    --ignore-gitleaks-allow --config "$policy_root/.gitleaks.toml" "$@" .
}

cd "$(git rev-parse --show-toplevel)"

status=0
case "$mode" in
  --staged)
    run_gitleaks --pre-commit --staged || status=$?
    ;;
  --range)
    if [ $# -eq 0 ]; then
      echo >&2 "gamecarry-hooks: --range needs revisions, for example main..HEAD"
      exit 2
    fi
    run_gitleaks --log-opts="$*" || status=$?
    ;;
  --history)
    run_gitleaks --log-opts="--full-history --all HEAD" || status=$?
    ;;
  *)
    echo >&2 "usage: scan-secrets.sh --staged | --range <revisions> | --history"
    exit 2
    ;;
esac

if [ "$status" -ne 0 ]; then
  cat >&2 <<'MESSAGE'
gamecarry-hooks: the secret scan found a problem (see the rule and file above).
Remove the value from the change. If the value was real, revoke it now.
If it is a safe example, add a narrow exception to .gitleaks.toml.
MESSAGE
  exit 1
fi
