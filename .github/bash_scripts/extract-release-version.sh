#!/bin/bash
# Prints the release version from a release branch name.
# Branch format: releases/<M>.x.x/<M>.<m>.x/<M>.<m>.<p>-rc<N>
# Example: releases/7.x.x/7.1.x/7.1.0-rc1 -> 7.1.0-rc1 (rc) or 7.1.0 (prod)
# Any other name fails, so nothing is tagged from it.
set -euo pipefail

branch="${1:?branch name required}"
mode="${2:-rc}"

pattern='^releases/([0-9]+)\.x\.x/([0-9]+)\.([0-9]+)\.x/(([0-9]+)\.([0-9]+)\.[0-9]+)-rc([0-9]+)$'
if [[ ! "$branch" =~ $pattern ]]; then
    echo "Branch '$branch' is not a release branch (expected releases/<M>.x.x/<M>.<m>.x/<M>.<m>.<p>-rc<N>)" >&2
    exit 1
fi
if [[ "${BASH_REMATCH[1]}" != "${BASH_REMATCH[5]}" || "${BASH_REMATCH[2]}" != "${BASH_REMATCH[5]}" || "${BASH_REMATCH[3]}" != "${BASH_REMATCH[6]}" ]]; then
    echo "Branch '$branch' has folders that do not agree with version ${BASH_REMATCH[4]}" >&2
    exit 1
fi

version="${BASH_REMATCH[4]}"
rc_number="${BASH_REMATCH[7]}"
case "$mode" in
    rc)   echo "${version}-rc${rc_number}" ;;
    prod) echo "$version" ;;
    *)    echo "Unknown mode '$mode' (use rc or prod)" >&2; exit 1 ;;
esac
