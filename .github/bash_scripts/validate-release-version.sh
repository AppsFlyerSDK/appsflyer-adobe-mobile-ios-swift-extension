#!/bin/bash
# Checks the release version against EXTENSION_VERSION in the code. CI never writes the version:
# set EXTENSION_VERSION in the release PR.
#   rc   -> <EXTENSION_VERSION>-rc<N>  (for example 7.1.0-rc1)
#   prod -> <EXTENSION_VERSION>        (for example 7.1.0)
# Usage: validate-release-version.sh <rc|prod> <version> [constants file]
set -euo pipefail

mode="${1:?mode required (rc or prod)}"
version="${2:?version required}"
constants="${3:-AppsFlyerAdobeExtension/Sources/AppsFlyerConstants.swift}"

code_version="$(sed -n -E 's/.*static let EXTENSION_VERSION = "([^"]*)".*/\1/p' "$constants" | head -1)"
if [[ -z "$code_version" ]]; then
    echo "EXTENSION_VERSION not found in $constants" >&2
    exit 1
fi

escaped="${code_version//./\\.}"
case "$mode" in
    rc)   pattern="^${escaped}-rc[0-9]+$" ;;
    prod) pattern="^${escaped}$" ;;
    *)    echo "Unknown mode '$mode' (use rc or prod)" >&2; exit 1 ;;
esac

if [[ ! "$version" =~ $pattern ]]; then
    echo "Version '$version' does not agree with EXTENSION_VERSION $code_version (mode $mode). Set EXTENSION_VERSION in the release PR." >&2
    exit 1
fi
echo "Version $version agrees with EXTENSION_VERSION $code_version"
