#!/usr/bin/env bash
# Independent Linux preview artifact. No deploy/release, no dirty checkout.
set -euo pipefail
[[ $# == 4 ]] || { echo "usage: $0 PACKAGE_DIR EVIDENCE_DIR CANONICAL_ARCHIVE SOURCE_CACHE"; exit 2; }
root=$(cd "$(dirname "$0")/../.." && pwd)
package=$(realpath -m "$1");evidence=$(realpath -m "$2");archive=$(realpath -m "$3");cache=$(realpath -m "$4")
mkdir -p "$package" "$evidence" "$cache"
[[ -z $(ls -A "$package") ]] || { echo "Choose an empty package directory"; exit 2; }
work=$(mktemp -d "$(dirname "$package")/.full2m-stage.XXXXXX")
trap 'rm -rf "$work"' EXIT
source_sha=$(git -C "$root" rev-parse HEAD);source_tree=$(git -C "$root" rev-parse HEAD^{tree})
printf 'source=%s\ntree=%s\nGodot=%s\n' "$source_sha" "$source_tree" "$(godot --version)" > "$evidence/source-context.log"
git -C "$root" archive "$source_sha" godot | tar -xf - -C "$work"
project="$work/godot"
# Same native plugin inputs as the existing release exporter.
python3 "$project/tools/install_voxel_tools.py" --project "$project" 2>&1 | tee "$evidence/voxel-install.log"
python3 "$project/tools/install_terrain3d_pinned.py" 2>&1 | tee "$evidence/terrain3d-install.log"
godot --headless --path "$project" --editor --import --quit 2>&1 | tee "$evidence/import.log"
python3 "$project/tools/stage_swiss_native_archive.py" --project "$project" --archive "$archive" --source-cache "$cache" 2>&1 | tee "$evidence/source-archive.log"
sha256sum "$archive" > "$evidence/source-archive.sha256"
cp "$project/assets/elevation/swiss/detail_full/manifest.json" "$evidence/full-source-manifest.json"
godot --headless --path "$project" --script res://tests/swiss_full_2m_archive_qa.gd -- --require-full-swiss-archive 2>&1 | tee "$evidence/source-physics.log"
godot --headless --path "$project" --export-release 'Linux x86_64' "$package/TireChaos.x86_64" 2>&1 | tee "$evidence/export.log"
test -s "$package/TireChaos.pck"
test -s "$package/TireChaos.x86_64"
chmod +x "$package/TireChaos.x86_64"
find "$package" -name libvoxel.linux.template_release.x86_64.so -type f | grep -q .
find "$package" -name libterrain.linux.release.x86_64.so -type f | grep -q .
# Test the actual exported executable, outside the project, no runtime source.
for mode in baseline full; do
  args=()
  [[ $mode == baseline ]] || args+=(--swiss-survey-detail-full)
  (cd "$package"; XDG_DATA_HOME="$work/isolated-$mode" timeout 120 ./TireChaos.x86_64 --headless -- --swiss-full-archive-runtime-qa "${args[@]}") 2>&1 | tee "$evidence/packaged-$mode.log"
done
python3 - "$evidence" <<'PY'
import json,sys
from pathlib import Path
p=Path(sys.argv[1])
for mode in ('baseline','full'):
    s=(p/f'packaged-{mode}.log').read_text();assert 'SCRIPT ERROR:' not in s and 'SHADER ERROR:' not in s
    rows=[json.loads(line.split('PACKAGED_SWISS_2M_WITNESS ',1)[1]) for line in s.splitlines() if 'PACKAGED_SWISS_2M_WITNESS ' in line]
    assert len(rows)==1 and rows[0]['failures']==0 and rows[0]['native_export'] is True
    assert rows[0]['requested']==rows[0]['enabled']==(mode=='full')
    if mode=='full':
        assert rows[0]['assertions']>=13 and 'PACKAGED_SWISS_2M_JOLT_RAYS 4/4' in s
    else:assert rows[0]['assertions']>=5
print('Verified actual exported native startup and opt-in physical Jolt witness')
PY
cp "$project/LICENSE" "$project/assets/ASSET-SOURCES.md" "$project/GPU-PLAYTEST.md" "$package/"
cp "$project/assets/elevation/swiss/detail_full/NOTICE.md" "$package/SWISS-FULL-2M-NOTICE.md"
cp "$project/assets/elevation/NOTICES.txt" "$package/ELEVATION-NOTICES.txt"
cp "$project/assets/voxel/VOXEL-TOOLS-LICENSE.md" "$package/VOXEL-TOOLS-LICENSE.md"
cp "$project/assets/fonts/OFL.txt" "$package/FONT-OFL.txt"
cp "$project/assets/audio/field/SOURCES.md" "$package/AUDIO-SOURCES.md"
printf 'Native experimental full 2m source bundled, OFF by default. Launch ./TireChaos.x86_64 -- --swiss-survey-detail-full for optional full-source Swiss terrain.\nSource: %s\nArchive SHA256: 0a1f98ebecd64607df762fb0d5e6d3ea6640f229a47f53ff86df13d4e33c702f\nNo runtime download.\n' "$source_sha" > "$package/SWISS-FULL-2M-PREVIEW.txt"
(cd "$package"; find . -type f ! -name SHA256SUMS.txt -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS.txt)
