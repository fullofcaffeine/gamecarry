#!/usr/bin/env sh
# GameCarry checks for the Git hooks. Called from .beads/hooks/pre-commit and
# .beads/hooks/pre-push with the hook name, then the arguments Git gave.
#
#   pre-commit  checks the staged content.
#   pre-push    checks the commits that the push sends. This also catches a
#               commit that was made with `git commit --no-verify`.
#
# The checks only read. They never change a file, the index or a commit.
# CI runs the same two scripts, and CI is the check that cannot be skipped.
set -eu

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
hook=${1:-}
[ $# -gt 0 ] && shift

if ! command -v node >/dev/null 2>&1; then
  echo >&2 "gamecarry-hooks: node is not installed, so the file policy cannot run. Install the Node version in .node-version."
  exit 1
fi

# Standard input is closed for the checks, so that they cannot consume the
# list of refs that the pre-push loop below still has to read.
check() {
  node "$script_dir/check-file-policy.mjs" "$@" < /dev/null
  sh "$script_dir/scan-secrets.sh" "$@" < /dev/null
}

case "$hook" in
  pre-commit)
    check --staged
    ;;
  pre-push)
    remote=${1:-}
    zero=0000000000000000000000000000000000000000
    # Git writes one line for each ref: <local ref> <local id> <remote ref> <remote id>
    while read -r _local_ref local_id _remote_ref remote_id; do
      # An all-zero local id means the push deletes the ref: nothing to check.
      case "$local_id" in "" | "$zero"*) continue ;; esac
      if [ "${remote_id#"$zero"}" = "$remote_id" ] &&
        git cat-file -e "$remote_id^{commit}" 2>/dev/null; then
        check --range "$remote_id..$local_id"
      else
        # A new ref, or a remote commit that this clone does not have.
        case "$remote" in
          "" | *[!A-Za-z0-9._/-]*)
            # The push names a URL or a path, not a configured remote. Git
            # keeps no record of what such a remote has, so check every
            # commit of the pushed ref.
            check --range "$local_id"
            ;;
          *)
            # Check every commit that no branch of the remote has yet.
            check --range "$local_id" --not "--remotes=$remote"
            ;;
        esac
      fi
    done
    ;;
  *)
    echo >&2 "gamecarry-hooks: unknown hook '$hook'"
    exit 2
    ;;
esac
