#!/usr/bin/env bash
# Independent cross-export; never publishes or rewrites any GitHub release asset.
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
[[ $# == 1 ]] || { echo "usage: $0 /absolute/output-directory"; exit 2; }
output=$(realpath -m "$1")
mkdir -p "$output"
archive="$output/TireChaos-macOS-arm64.zip"
[[ ! -e "$archive" ]] || { echo "Refusing to overwrite $archive"; exit 2; }
work=$(mktemp -d "$output/.macos-build.XXXXXX")
trap 'rm -rf "$work"' EXIT
source_sha=$(git -C "$root" rev-parse HEAD)
version=$(git -C "$root" show "$source_sha:godot/VERSION" | tr -d '\r\n')
[[ "$version" =~ ^v([0-9]+\.[0-9]+\.[0-9]+)([-.][A-Za-z0-9.]+)?$ ]]
numeric=${BASH_REMATCH[1]}
# Build the committed tree in isolation. Godot arm64 requires ETC2/ASTC
# imports; do not change the desktop/Web checkout or generated import files.
mkdir -p "$work/project" "$work/package"
git -C "$root" archive "$source_sha" godot | tar -xf - -C "$work/project"
project="$work/project/godot"
python3 - "$project" "$numeric" <<'STAGE_MACOS'
import re, sys
from pathlib import Path
project = Path(sys.argv[1])
p = project / "project.godot"
s = p.read_text()
key = "textures/vram_compression/import_etc2_astc"
if re.search(rf"^{key}=.*$", s, re.M):
    s = re.sub(rf"^{key}=.*$", f"{key}=true", s, flags=re.M)
else:
    s = s.replace("[rendering]\n", f"[rendering]\n{key}=true\n")
assert f"{key}=true" in s
p.write_text(s)
p = project / "export_presets.cfg"
s = p.read_text()
for key in ("application/short_version", "application/version"):
    s, count = re.subn(rf'^{key}="[^"]*"$', f'{key}="{sys.argv[2]}"', s, flags=re.M)
    assert count == 1, f"unexpected {key} count {count}"
p.write_text(s)
STAGE_MACOS
godot --version | grep -q '^4\.8\.stable\.'
python3 "$project/tools/install_voxel_tools.py" --project "$project"
python3 "$project/tools/install_terrain3d_pinned.py"
python3 "$project/tools/stage_irish_dingle_native.py" --project "$project"
godot --headless --path "$project" --editor --import --quit
godot --headless --path "$project" --export-release 'macOS Apple Silicon' "$work/package/TireChaos.app"
test -d "$work/package/TireChaos.app"
find "$work/package/TireChaos.app" -name libvoxel.macos.template_release.universal -type f | grep -q .
find "$work/package/TireChaos.app" -name libterrain.macos.release.framework -type d | grep -q .
package="$work/package"
cp "$project/LICENSE" "$project/assets/ASSET-SOURCES.md" "$project/GPU-PLAYTEST.md" "$package/"
cp "$project/assets/voxel/VOXEL-TOOLS-LICENSE.md" "$package/VOXEL-TOOLS-LICENSE.md"
cp "$project/assets/fonts/OFL.txt" "$package/FONT-OFL.txt"
cp "$project/assets/fonts/OFL-UI-SYMBOLS.txt" "$package/FONT-UI-SYMBOLS-OFL.txt"
cp "$project/assets/elevation/NOTICES.txt" "$package/ELEVATION-NOTICES.txt"
cp "$project/assets/elevation/everest/NOTICES.txt" "$package/EVEREST-ELEVATION-NOTICES.txt"
cp "$project/assets/audio/field/SOURCES.md" "$package/AUDIO-SOURCES.md"
cp "$project/MACOS-README.md" "$package/MACOS-README.md"
cp "$project/IRISH-DINGLE-SOURCE.md" "$package/IRISH-DINGLE-SOURCE.md"
cp "$project/assets/elevation/irish_dingle_native/NOTICE.md" "$package/IRISH-DINGLE-NOTICE.md"
printf 'Tire Chaos %s\nSource: %s\nExporter: %s\nArchitecture: arm64\nSigning: Built-in ad hoc, not notarized\n' "$version" "$source_sha" "$(godot --version)" > "$package/BUILD-INFO.txt"
# Preserve Unix mode, symlinks and the signed app bundle without modifying it.
(cd "$package"; zip -q -r -y "$work/preview.zip" .)
python3 "$root/godot/tools/verify_macos_package.py" "$work/preview.zip" --version "$numeric" --source "$source_sha" > "$work/verification.json"
mv "$work/preview.zip" "$archive"
mv "$work/verification.json" "$output/macos-arm64-verification.json"
(cd "$output"; sha256sum "$(basename "$archive")" > SHA256SUMS-macOS-arm64.txt)
cat "$output/macos-arm64-verification.json"
