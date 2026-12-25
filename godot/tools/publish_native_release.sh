#!/usr/bin/env bash
# This script only runs after the tagged commit passed all QA and package jobs.
set -euo pipefail
: "${GITHUB_REPOSITORY:?}" "${RELEASE_VERSION:?}" "${PACKAGE_DIR:?}" "${GH_TOKEN:?}"
[[ "$RELEASE_VERSION" =~ ^v[0-9]+\.[0-9]+\.[0-9]+([.-][A-Za-z0-9.]+)?$ ]]
command -v gh >/dev/null
cd "$PACKAGE_DIR"
files=(TireChaos-Windows-x64.zip TireChaos-Linux-x64.tar.gz TireChaos-macOS-arm64.zip)
for file in "${files[@]}"; do test -s "$file"; done
# Never replace a previously published asset silently. An interrupted or manually
# created release can be completed using the already-published bytes.
if ! gh release view "$RELEASE_VERSION" --repo "$GITHUB_REPOSITORY" --json assets,isDraft > existing.json; then
  (sha256sum "${files[@]}" > SHA256SUMS.txt)
  extra=()
  [[ "$RELEASE_VERSION" == *-* ]] && extra+=(--prerelease)
  gh release create "$RELEASE_VERSION" "${files[@]}" SHA256SUMS.txt --repo "$GITHUB_REPOSITORY" --verify-tag --title "Tire Chaos $RELEASE_VERSION" --generate-notes "${extra[@]}"
else
  mkdir -p published
  for file in "${files[@]}"; do
    if python3 -c 'import json,sys; sys.exit(not any(a["name"]==sys.argv[1] for a in json.load(open("existing.json"))["assets"]))' "$file"; then
      gh release download "$RELEASE_VERSION" --repo "$GITHUB_REPOSITORY" --pattern "$file" --dir published
    else
      gh release upload "$RELEASE_VERSION" "$file" --repo "$GITHUB_REPOSITORY"
      cp "$file" "published/$file"
    fi
  done
  (cd published; sha256sum "${files[@]}" > SHA256SUMS.txt)
  if python3 -c 'import json,sys; sys.exit(not any(a["name"]=="SHA256SUMS.txt" for a in json.load(open("existing.json"))["assets"]))'; then
    gh release download "$RELEASE_VERSION" --repo "$GITHUB_REPOSITORY" --pattern SHA256SUMS.txt --dir .
    cmp SHA256SUMS.txt published/SHA256SUMS.txt
  else
    gh release upload "$RELEASE_VERSION" published/SHA256SUMS.txt --repo "$GITHUB_REPOSITORY"
  fi
  if python3 -c 'import json,sys; sys.exit(not json.load(open("existing.json"))["isDraft"])'; then
    gh release edit "$RELEASE_VERSION" --repo "$GITHUB_REPOSITORY" --draft=false
  fi
fi
# Verify all four expected assets exist before claiming success.
gh release view "$RELEASE_VERSION" --repo "$GITHUB_REPOSITORY" --json assets,isDraft,url > final-release.json
python3 - <<'PY'
import json
r=json.load(open('final-release.json'))
a={x['name'] for x in r['assets']}
assert not r['isDraft'] and {'TireChaos-Windows-x64.zip','TireChaos-Linux-x64.tar.gz','TireChaos-macOS-arm64.zip','SHA256SUMS.txt'} <= a
print(r['url'])
PY
