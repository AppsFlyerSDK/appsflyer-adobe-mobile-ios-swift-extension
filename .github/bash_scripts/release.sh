#!/bin/bash
# Moves releasenotes.<X.Y.Z> into RELEASENOTES.md as a "### X.Y.Z" section and deletes the file.
# Each line becomes a "* " item; a line that already starts with "* " or "- " keeps its marker.
# Usage: release.sh X.Y.Z
set -euo pipefail

version="${1:-}"
notes="releasenotes.$version"

if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Usage: release.sh X.Y.Z (got '$version')" >&2
    exit 1
fi
if [[ ! -f "$notes" ]]; then
    echo "$notes is missing" >&2
    exit 1
fi

new_file="$(mktemp)"
{
    printf '### %s\n' "$version"
    awk 'NF { if ($0 ~ /^[*-] /) print; else print "* " $0 }' "$notes"
    printf '\n'
    cat RELEASENOTES.md
} > "$new_file"
mv "$new_file" RELEASENOTES.md
rm "$notes"
echo "Added $version to RELEASENOTES.md"
