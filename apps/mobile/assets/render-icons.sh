#!/bin/sh
# Renders the pictures of the mobile application from the brand files.
# It needs rsvg-convert (librsvg). Run it after a change of assets/brand.
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
brand="$here/../../../assets/brand"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# The shapes of one mark file, without the <svg> and <title> lines.
shapes() {
  grep -E '^\s*<(circle|path) ' "$1"
}

# $1 mark file, $2 scale of the 64-unit mark on a 1024 canvas, $3 background or "none",
# $4 attributes for all shapes (the one-colour mark gets its colour from its group).
canvas() {
  offset=$(awk "BEGIN { printf \"%.2f\", (1024 - 64 * $2) / 2 }")
  # The mark is 2 units below the middle of its own box, so move it up.
  up=$(awk "BEGIN { printf \"%.2f\", (1024 - 64 * $2) / 2 - 1 * $2 }")
  printf '<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">\n'
  [ "$3" = none ] || printf '<rect width="1024" height="1024" fill="%s"/>\n' "$3"
  printf '<g transform="translate(%s %s) scale(%s)" %s>\n' "$offset" "$up" "$2" "${4:-}"
  shapes "$1"
  printf '</g>\n</svg>\n'
}

# The launcher icon: the mark on Chalk.
canvas "$brand/gamecarry-mark.svg" 10 '#f4f1e8' > "$work/icon.svg"
rsvg-convert -w 1024 -h 1024 "$work/icon.svg" -o "$here/icon.png"

# Android cuts an adaptive icon to a circle or a square. The middle 66 percent is always visible.
canvas "$brand/gamecarry-mark.svg" 8.5 none > "$work/foreground.svg"
rsvg-convert -w 1024 -h 1024 "$work/foreground.svg" -o "$here/adaptive-foreground.png"
canvas "$brand/gamecarry-mark-mono.svg" 8.5 none 'fill="#000000" stroke="#000000" stroke-width="0"' > "$work/monochrome.svg"
rsvg-convert -w 1024 -h 1024 "$work/monochrome.svg" -o "$here/adaptive-monochrome.png"

# The mark in the top bar, 40 units high on the densest screen.
rsvg-convert -w 160 -h 160 "$brand/gamecarry-mark.svg" -o "$here/mark-light.png"
rsvg-convert -w 160 -h 160 "$brand/gamecarry-mark-dark.svg" -o "$here/mark-dark.png"
