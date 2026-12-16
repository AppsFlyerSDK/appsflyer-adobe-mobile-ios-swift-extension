#!/bin/bash
# Production must contain exactly the code of the RC that QA tested.
# Compares HEAD with the RC tag. Only the release notes may differ.
# Usage: check-prod-matches-rc.sh <rc tag>
set -euo pipefail

rc_tag="${1:?rc tag required}"
if ! git rev-parse -q --verify "refs/tags/$rc_tag" > /dev/null; then
    echo "RC tag $rc_tag not found. Production releases only a tagged RC." >&2
    exit 1
fi

notes=(':(exclude)RELEASENOTES.md' ':(exclude)releasenotes.*')
if ! git diff --quiet "$rc_tag" HEAD -- . "${notes[@]}"; then
    echo "HEAD differs from $rc_tag. Production would contain code that QA did not test. Create the next RC first." >&2
    git diff --stat "$rc_tag" HEAD -- . "${notes[@]}" >&2
    exit 1
fi
echo "HEAD matches $rc_tag (release notes excluded)"
