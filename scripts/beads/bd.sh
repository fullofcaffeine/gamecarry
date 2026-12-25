#!/usr/bin/env sh
set -eu

# Reviewed Beads source revision:
# c3e600c940ad6ac082934ca5242f1ca1dde7ecb1
EXPECTED_VERSION='bd version 1.1.0 (c3e600c94)'
WORKTREE_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
COMMON_DIR=$(git -C "$WORKTREE_ROOT" rev-parse --git-common-dir 2>/dev/null || true)
case "$COMMON_DIR" in
  /*) ;;
  "")
    echo "gamecarry-beads: unable to resolve the shared Git repository" >&2
    exit 2
    ;;
  *) COMMON_DIR="$WORKTREE_ROOT/$COMMON_DIR" ;;
esac
PRIMARY_ROOT=$(CDPATH= cd -- "$COMMON_DIR/.." && pwd)
BD_BIN=${GAMECARRY_BD_BIN:-}

has_beads_database() {
  for database in dolt embeddeddolt proxieddb beads.db bd.db; do
    # A dangling link counts as a database, so that it is not skipped silently.
    if [ -e "$PRIMARY_ROOT/.beads/$database" ] || [ -L "$PRIMARY_ROOT/.beads/$database" ]; then
      return 0
    fi
  done
  return 1
}

# A public clone has no Beads database, and its owner does not need Beads. Only
# the automatic calls are skipped: the Git hooks and the session hooks of coding
# assistants. The secret scan and the file policy run before the Beads part of a
# Git hook, so they are not skipped. A command that a person types, and each
# checkout that has a database, still need the reviewed client.
if ! has_beads_database; then
  case "${1:-} ${2:-}" in
    'hooks run') exit 3 ;; # The Git hooks read 3 as "no database, continue".
    'codex-hook '*) exit 0 ;;
    'prime --hook-json')
      printf '%s\n' '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":""}}'
      exit 0
      ;;
  esac
fi

require_route() {
  route_file=$1
  route_text=$2
  if [ ! -f "$route_file" ] || ! grep -F "$route_text" "$route_file" >/dev/null; then
    echo "gamecarry-beads: reviewed client route is missing from $route_file" >&2
    echo "gamecarry-beads: generated hook setup may have overwritten the guard; restore it before using Beads" >&2
    exit 2
  fi
}

require_route "$WORKTREE_ROOT/.codex/hooks.json" 'scripts/beads/bd.sh codex-hook'
require_route "$WORKTREE_ROOT/.claude/settings.json" 'scripts/beads/bd.sh prime --hook-json'
for hook_name in post-checkout post-merge pre-commit pre-push prepare-commit-msg; do
  require_route "$PRIMARY_ROOT/.beads/hooks/$hook_name" 'scripts/beads/bd.sh'
done

if [ -z "$BD_BIN" ]; then
  BD_BIN=$(command -v bd || true)
fi

if [ -z "$BD_BIN" ] || [ ! -x "$BD_BIN" ]; then
  echo "gamecarry-beads: reviewed bd executable is unavailable on PATH" >&2
  exit 2
fi

# Read only standard output. Beads writes advice, such as a second `bd` on PATH,
# to standard error, and that text is not part of the version.
ACTUAL_VERSION=$("$BD_BIN" -C "$PRIMARY_ROOT" version 2>/dev/null) || {
  echo "gamecarry-beads: unable to inspect $BD_BIN" >&2
  exit 2
}

if [ "$ACTUAL_VERSION" != "$EXPECTED_VERSION" ]; then
  echo "gamecarry-beads: refusing unreviewed client" >&2
  echo "gamecarry-beads: expected: $EXPECTED_VERSION" >&2
  echo "gamecarry-beads: found:    $ACTUAL_VERSION at $BD_BIN" >&2
  echo "gamecarry-beads: follow the beads skill recovery procedure; do not ignore schema skew" >&2
  exit 2
fi

if ! "$BD_BIN" -C "$PRIMARY_ROOT" --readonly info --json >/dev/null; then
  echo "gamecarry-beads: client/database compatibility preflight failed" >&2
  echo "gamecarry-beads: no write was attempted; follow the beads skill recovery procedure" >&2
  exit 2
fi

if [ "${1:-}" = check ]; then
  printf 'gamecarry-beads: OK: %s at %s; read-only schema handshake passed\n' "$ACTUAL_VERSION" "$BD_BIN"
  exit 0
fi

if [ "${1:-}" = preflight ]; then
  shift
  exec node "$WORKTREE_ROOT/scripts/beads/preflight.mjs" "$@"
fi

if [ "$#" -eq 0 ]; then
  echo "usage: scripts/beads/bd.sh check | <bd arguments...>" >&2
  exit 2
fi

exec "$BD_BIN" -C "$PRIMARY_ROOT" "$@"
