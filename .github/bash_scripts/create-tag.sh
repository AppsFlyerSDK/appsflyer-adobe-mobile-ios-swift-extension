#!/bin/bash
# Creates and pushes an annotated tag. Never moves a tag: a re-run with the tag on the same commit passes.
# Usage: create-tag.sh <tag> <commit sha> <message>
set -euo pipefail

tag="${1:?tag required}"
sha="${2:?commit sha required}"
message="${3:?message required}"

if git rev-parse -q --verify "refs/tags/$tag" > /dev/null; then
    tagged="$(git rev-parse "$tag^{commit}")"
    if [[ "$tagged" != "$sha" ]]; then
        echo "Tag $tag is on $tagged, not on $sha. A tag never moves. For new changes, create the next RC branch (rc<N+1>)." >&2
        exit 1
    fi
    echo "Tag $tag is already on $sha"
    exit 0
fi

git -c user.name="github-actions[bot]" -c user.email="github-actions[bot]@users.noreply.github.com" \
    tag -a "$tag" "$sha" -m "$message"
git push origin "refs/tags/$tag"
echo "Pushed tag $tag on $sha"
