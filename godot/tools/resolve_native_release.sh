#!/usr/bin/env bash
# Runs only after main/tag build + desktop package jobs succeeded.
set -euo pipefail
: "${GITHUB_REPOSITORY:?}" "${GITHUB_REF_NAME:?}" "${GITHUB_REF_TYPE:?}" "${GITHUB_OUTPUT:?}" "${GH_TOKEN:?}"
commit=$(git rev-parse HEAD)
if [[ "$GITHUB_REF_TYPE" == tag ]]; then
  version=$GITHUB_REF_NAME
elif [[ "$GITHUB_REF_TYPE" == branch && "$GITHUB_REF_NAME" == main ]]; then
  version=$(tr -d '\r\n' < godot/VERSION)
else
  echo 'Only main or a version tag may publish a Release.' >&2; exit 1
fi
[[ "$version" =~ ^v[0-9]+\.[0-9]+\.[0-9]+([.-][A-Za-z0-9.]+)?$ ]]
# Resolve lightweight and annotated tags without changing them. Check command
# exit status explicitly; a network failure must not look like a missing tag.
refs=$(git ls-remote --tags "https://github.com/$GITHUB_REPOSITORY.git" "refs/tags/$version" "refs/tags/$version^{}")
remote=$(printf '%s\n' "$refs" | awk '$2 ~ /\^\{\}$/ {print $1; found=1} END{if(!found) exit 1}' || true)
if [[ -z "$remote" ]]; then remote=$(printf '%s\n' "$refs" | awk 'NF{print $1; exit}'); fi
if [[ -z "$remote" ]]; then
  [[ "$GITHUB_REF_TYPE" == branch ]]
  # The workflow token does not recursively trigger a second tag workflow.
  created=$(gh api --method POST "repos/$GITHUB_REPOSITORY/git/refs" -f ref="refs/tags/$version" -f sha="$commit" --jq .object.sha)
  [[ "$created" == "$commit" ]]
elif [[ "$remote" != "$commit" ]]; then
  if [[ "$GITHUB_REF_TYPE" == branch ]]; then
    echo "Version $version already belongs to an earlier commit; only normal CI artifacts for this push. Bump godot/VERSION for a new permanent Release."
    echo 'publish=false' >> "$GITHUB_OUTPUT"; exit 0
  fi
  echo 'Tag no longer refers to this checked-out commit; refusing release.' >&2; exit 1
fi
printf 'publish=true\nversion=%s\n' "$version" >> "$GITHUB_OUTPUT"
