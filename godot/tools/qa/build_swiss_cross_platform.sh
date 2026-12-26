#!/usr/bin/env bash
# QA-only cross export, exact source checked out separately. Never deploy.
set -euo pipefail
[[ $# == 6 ]] || { echo "usage: $0 SOURCE_ROOT PLATFORM OUTPUT EVIDENCE CANONICAL_ARCHIVE SOURCE_CACHE"; exit 2; }
source_root=$(realpath "$1");platform="$2";output=$(realpath -m "$3");evidence=$(realpath -m "$4");archive=$(realpath -m "$5");cache=$(realpath -m "$6")
qa=$(cd "$(dirname "$0")" && pwd)
source_sha=e67d1a02510167da3845ce2ae68bd9a3cc07923c
source_tree=73d82224ab0bd5fc9f16a0c1fbc2269daada9304
[[ $(git -C "$source_root" rev-parse HEAD) == "$source_sha" ]]
[[ $(git -C "$source_root" rev-parse HEAD^{tree}) == "$source_tree" ]]
[[ $platform == windows-x86_64 || $platform == macos-arm64 ]]
mkdir -p "$output" "$evidence" "$cache"
[[ -z $(ls -A "$output") ]]
work=$(mktemp -d "$(dirname "$output")/.cross-native-stage.XXXXXX")
trap 'rm -rf "$work"' EXIT
printf 'source=%s\ntree=%s\nplatform=%s\nGodot=%s\nforeign_game_launched=false\n' "$source_sha" "$source_tree" "$platform" "$(godot --version)" > "$evidence/source-context.log"
git -C "$source_root" archive "$source_sha" godot | tar -xf - -C "$work"
project="$work/godot";package="$work/package";mkdir -p "$package"
version=$(cat "$project/VERSION" | tr -d '\r\n')
[[ "$version" =~ ^v([0-9]+\.[0-9]+\.[0-9]+)([-.][A-Za-z0-9.]+)?$ ]]
numeric=${BASH_REMATCH[1]}
if [[ $platform == macos-arm64 ]]; then
  # Same isolated Mac export normalization as the exact source's existing
  # build_macos.sh; nothing in the committed game tree is modified.
  python3 - "$project" "$numeric" <<'PY'
import re,sys
from pathlib import Path
project=Path(sys.argv[1]);p=project/'project.godot';s=p.read_text();key='textures/vram_compression/import_etc2_astc'
if re.search(rf'^{key}=.*$',s,re.M):s=re.sub(rf'^{key}=.*$',f'{key}=true',s,flags=re.M)
else:s=s.replace('[rendering]\n',f'[rendering]\n{key}=true\n')
assert f'{key}=true' in s;p.write_text(s)
p=project/'export_presets.cfg';s=p.read_text()
for key in ('application/short_version','application/version'):
    s,count=re.subn(rf'^{key}="[^"]*"$',f'{key}="{sys.argv[2]}"',s,flags=re.M);assert count==1
p.write_text(s)
PY
fi
python3 "$project/tools/install_voxel_tools.py" --project "$project" 2>&1 | tee "$evidence/voxel-install.log"
python3 "$project/tools/install_terrain3d_pinned.py" 2>&1 | tee "$evidence/terrain3d-install.log"
godot --headless --path "$project" --editor --import --quit 2>&1 | tee "$evidence/import.log"
python3 "$project/tools/stage_swiss_native_archive.py" --project "$project" --archive "$archive" --source-cache "$cache" 2>&1 | tee "$evidence/source-archive.log"
sha256sum "$archive" > "$evidence/source-archive.sha256"
cp "$project/assets/elevation/swiss/detail_full/manifest.json" "$evidence/full-source-manifest.json"
# Both foreign export presets remain exact game source. Check the browser
# exclusion directly from the same package source (earlier actual Web-stage
# test independently verified the same tree's staging rule).
python3 - "$project" > "$evidence/web-native-policy.log" <<'PY'
from pathlib import Path
import sys
p=Path(sys.argv[1]);s=(p/'export_presets.cfg').read_text();web=s.split('[preset.1]')[0]
assert 'exclude_filter="assets/elevation/swiss/detail_full/*,' in web
assert 'assets/elevation/swiss/detail_full/*.bin' not in web
assert 'assets/elevation/swiss/detail_full/*.bin' in s.split('[preset.1]')[1]
assert 'shutil.rmtree(full_swiss)' in (p/'tools/build_web.py').read_text()
assert '"--swiss-survey-detail-full"' not in (p/'scripts/world_preview_profile.gd').read_text().split('const DEFAULTS')[1].split(']')[0]
print('Exact e67d1a0 source native archive opt-in and Web exclusions retained (static policy; no Web launch)')
PY
if [[ $platform == windows-x86_64 ]]; then
  godot --headless --path "$project" --export-release 'Windows Desktop' "$package/TireChaos.exe" 2>&1 | tee "$evidence/export.log"
  test -s "$package/TireChaos.exe";test -s "$package/TireChaos.pck"
  pck="$package/TireChaos.pck"
  python3 "$qa/verify_swiss_windows_pe.py" "$package" | tee "$evidence/windows-binary.json"
else
  godot --headless --path "$project" --export-release 'macOS Apple Silicon' "$package/TireChaos.app" 2>&1 | tee "$evidence/export.log"
  test -d "$package/TireChaos.app"
  find "$package/TireChaos.app" -name libvoxel.macos.template_release.universal -type f | grep -q .
  find "$package/TireChaos.app" -name libterrain.macos.release.framework -type d | grep -q .
  mapfile -t packs < <(find "$package/TireChaos.app/Contents/Resources" -maxdepth 1 -name '*.pck' -type f)
  [[ ${#packs[@]} == 1 ]];pck=${packs[0]}
fi
# Do not launch foreign binaries. Mount only their exact exported PCK into
# an empty Linux Godot project and examine bytes using engine's real reader.
mkdir -p "$work/checker"
printf 'config_version=5\n[application]\nconfig/name="Foreign-native pack reader only"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n' > "$work/checker/project.godot"
godot --headless --path "$work/checker" --script "$qa/verify_swiss_cross_platform_pck.gd" -- "--pack=$pck" "--platform=$platform" 2>&1 | tee "$evidence/pck-witness.log"
python3 - "$evidence/pck-witness.log" "$platform" <<'PY'
import json,sys
from pathlib import Path
s=Path(sys.argv[1]).read_text();assert 'SCRIPT ERROR:' not in s and 'SHADER ERROR:' not in s
rows=[json.loads(line.split('CROSS_NATIVE_PCK_WITNESS ',1)[1]) for line in s.splitlines() if 'CROSS_NATIVE_PCK_WITNESS ' in line]
assert len(rows)==1 and rows[0]['platform']==sys.argv[2] and rows[0]['failures']==0 and rows[0]['assertions']>=12
assert rows[0]['counts']=={'pilot':42,'full':214} and rows[0]['foreign_game_launched'] is False
print('Verified foreign-native PCK with actual engine reader; target executable not launched')
PY
sha256sum "$pck" > "$evidence/pck.sha256"
# Include required acknowledgements, clear launch syntax, and exact provenance.
cp "$project/LICENSE" "$project/assets/ASSET-SOURCES.md" "$project/GPU-PLAYTEST.md" "$package/"
cp "$project/assets/elevation/swiss/detail_full/NOTICE.md" "$package/SWISS-FULL-2M-NOTICE.md"
cp "$project/assets/elevation/NOTICES.txt" "$package/ELEVATION-NOTICES.txt"
cp "$project/assets/elevation/everest/NOTICES.txt" "$package/EVEREST-ELEVATION-NOTICES.txt"
cp "$project/assets/voxel/VOXEL-TOOLS-LICENSE.md" "$package/VOXEL-TOOLS-LICENSE.md"
cp "$project/assets/fonts/OFL.txt" "$package/FONT-OFL.txt"
cp "$project/assets/audio/field/SOURCES.md" "$package/AUDIO-SOURCES.md"
if [[ $platform == macos-arm64 ]]; then
  cp "$project/MACOS-README.md" "$package/MACOS-README.md"
  printf 'Tire Chaos %s\nSource: %s\nExporter: %s\nArchitecture: arm64\nSigning: Built-in ad hoc, not notarized\n' "$version" "$source_sha" "$(godot --version)" > "$package/BUILD-INFO.txt"
  launch='TireChaos.app/Contents/MacOS/TireChaos -- --swiss-survey-detail-full'
  name='TireChaos-Swiss-full-2m-macOS-arm64.zip'
else
  printf 'Tire Chaos %s\nSource: %s\nExporter: %s\nArchitecture: x86_64\n' "$version" "$source_sha" "$(godot --version)" > "$package/BUILD-INFO.txt"
  launch='TireChaos.exe -- --swiss-survey-detail-full'
  name='TireChaos-Swiss-full-2m-Windows-x86_64.zip'
fi
printf 'Native experimental full 2m source bundled, OFF by default. Launch %s for optional full-source Swiss terrain.\nSource: %s\nArchive SHA256: 0a1f98ebecd64607df762fb0d5e6d3ea6640f229a47f53ff86df13d4e33c702f\nNo runtime download. Cross-exported; target executable not launched.\n' "$launch" "$source_sha" > "$package/SWISS-FULL-2M-PREVIEW.txt"
(cd "$package";find . -type f ! -name SHA256SUMS.txt -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS.txt)
# Preserve signed Mac app mode/symlinks. No mutation after signing.
(cd "$package";zip -q -r -y "$output/$name" .)
if [[ $platform == macos-arm64 ]]; then
  python3 "$project/tools/verify_macos_package.py" "$output/$name" --version "$numeric" --source "$source_sha" | tee "$evidence/macos-bundle.json"
else
  unzip -tq "$output/$name" | tee "$evidence/windows-zip.log"
fi
(cd "$output";sha256sum "$name" > SHA256SUMS.txt)
cp "$output/SHA256SUMS.txt" "$evidence/package.sha256"
