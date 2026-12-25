#!/usr/bin/env bash
# This script only runs after the tagged commit passed both QA and package jobs.
set -euo pipefail
: "${GITHUB_REPOSITORY:?}" "${GITHUB_REF_NAME:?}" "${GITHUB_REF_TYPE:?}" "${PACKAGE_DIR:?}" "${GH_TOKEN:?}"
[[ "$GITHUB_REF_TYPE" == tag && "$GITHUB_REF_NAME" =~ ^v[0-9]+\.[0-9]+\.[0-9]+([.-][A-Za-z0-9.]+)?$ ]]
command -v gh >/dev/null
cd "$PACKAGE_DIR"
files=(TireChaos-Windows-x64.zip TireChaos-Linux-x64.tar.gz)
for file in "${files[@]}"; do test -s "$file"; done
# Never replace a previously published asset silently. An interrupted or manually
# created release can be completed using the already-published bytes.
if ! gh release view "$GITHUB_REF_NAME" --repo "$GITHUB_REPOSITORY" --json assets,isDraft > existing.json; then
  (sha256sum "${files[@]}" > SHA256SUMS.txt)
  gh release create "$GITHUB_REF_NAME" "${files[@]}" SHA256SUMS.txt --repo "$GITHUB_REPOSITORY" --verify-tag --title "Tire Chaos $GITHUB_REF_NAME" --generate-notes
else
  mkdir -p published
  for file in "${files[@]}"; do
    if python3 -c 'import json,sys; sys.exit(not any(a["name"]==sys.argv[1] for a in json.load(open("existing.json"))["assets"]))' "$file"; then
      gh release download "$GITHUB_REF_NAME" --repo "$GITHUB_REPOSITORY" --pattern "$file" --dir published
    else
      gh release upload "$GITHUB_REF_NAME" "$file" --repo "$GITHUB_REPOSITORY"
      cp "$file" "published/$file"
    fi
  done
  (cd published; sha256sum "${files[@]}" > SHA256SUMS.txt)
  if python3 -c 'import json,sys; sys.exit(not any(a["name"]=="SHA256SUMS.txt" for a in json.load(open("existing.json"))["assets"]))'; then
    gh release download "$GITHUB_REF_NAME" --repo "$GITHUB_REPOSITORY" --pattern SHA256SUMS.txt --dir .
    cmp SHA256SUMS.txt published/SHA256SUMS.txt
  else
    gh release upload "$GITHUB_REF_NAME" published/SHA256SUMS.txt --repo "$GITHUB_REPOSITORY"
  fi
  if python3 -c 'import json,sys; sys.exit(not json.load(open("existing.json"))["isDraft"])'; then
    gh release edit "$GITHUB_REF_NAME" --repo "$GITHUB_REPOSITORY" --draft=false
  fi
fi
# Verify all three expected assets exist before claiming success.
gh release view "$GITHUB_REF_NAME" --repo "$GITHUB_REPOSITORY" --json assets,isDraft,url > final-release.json
python3 - <<'PY'
import json
r=json.load(open('final-release.json'))
a={x['name'] for x in r['assets']}
assert not r['isDraft'] and {'TireChaos-Windows-x64.zip','TireChaos-Linux-x64.tar.gz','SHA256SUMS.txt'} <= a
print(r['url'])
PY
