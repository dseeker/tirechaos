#!/usr/bin/env bash
# Artifact only: generate actual native terrain data if not bundled, prove
# exact original source/pilot hashes, then capture separately built actual
# scenes with the same base-DEM cameras. No Web inclusion or deployment.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
repo="$(git -C "$root" rev-parse --show-toplevel)"
out="${1:?pass empty review directory}";stage="${2:?pass empty normalized stage}";cache="${3:?pass isolated source cache}"
mkdir -p "$out" "$stage" "$cache"
out="$(realpath "$out")";stage="$(realpath "$stage")";cache="$(realpath "$cache")"
[[ "$stage" != "$root" && "$out" != "$root" && -z "$(ls -A "$out")" && -z "$(ls -A "$stage")" ]]
mkdir -p "$out/logs" "$out/frames" "$out/isolated-saves"
expected=2b6fef5f1e800f2f99a6f614b16b9b5abb383387e2cd3c74b930f82c965e36e3
{
  echo "Source commit: $(git -C "$repo" rev-parse HEAD)"
  echo "Source tree: $(git -C "$repo" rev-parse 'HEAD^{tree}')"
  echo "Game native software Compatibility only, not WebGL or Forward+ GPU proof"
  echo "Expected exact verified source archive manifest SHA256: $expected"
} > "$out/logs/source-context.log"
# Fresh runner needs the actual editor class/import cache before the source
# extraction script loads the packed Resource and project autoloads.
godot --headless --path "$root" --editor --import --quit 2>&1 | tee "$out/logs/import.log"
if grep -E 'SCRIPT ERROR:|Parse Error:|SHADER ERROR:' "$out/logs/import.log"; then exit 1;fi
/usr/bin/python3 -c 'from osgeo import gdal;import numpy,zlib,sys; print(sys.version);print("GDAL",gdal.VersionInfo(),"NumPy",numpy.__version__,"zlib",zlib.ZLIB_RUNTIME_VERSION)' | tee "$out/logs/source-tool-versions.log"

# The source generator checks exact 10m resource byte digest, every 144
# original provider hash, every 42 original pilot file, complete aligned
# source coverage and all 480 shared boundaries before marking complete.
if [[ ! -f "$root/assets/elevation/swiss/detail_full/manifest.json" ]]; then
  godot --headless --path "$root" --script res://tools/export_swiss_source_posts.gd -- --out="$cache/swiss_10m_posts.f32" | tee "$out/logs/extract-source.log"
  /usr/bin/python3 "$root/tools/prepare_swiss_full_2m_detail.py" --base-posts "$cache/swiss_10m_posts.f32" --cache "$cache" --out "$root/assets/elevation/swiss/detail_full" 2>&1 | tee "$out/logs/generate-source.log"
fi
# Strict digest: if runner's GDAL/zlib version produces different packed
# bytes, fail this exact archive review rather than silently label it exact.
/usr/bin/python3 "$root/tools/verify_swiss_full_2m_detail.py" --expected-manifest-sha "$expected" | tee "$out/logs/verify-source.log"
cp "$root/assets/elevation/swiss/detail_full/manifest.json" "$out/manifest.json"
cp "$root/assets/elevation/swiss/detail_full/NOTICE.md" "$out/NOTICE.md"
(cd "$repo" && zip -q -0 "$out/native-data.zip" godot/assets/elevation/swiss/detail_full/detail_*.bin godot/assets/elevation/swiss/detail_full/manifest.json godot/assets/elevation/swiss/detail_full/NOTICE.md)
sha256sum "$out/native-data.zip" > "$out/logs/native-data.sha256"
/usr/bin/python3 "$root/tools/verify_swiss_full_2m_detail.py" --archive "$out/native-data.zip" --expected-manifest-sha "$expected" | tee "$out/logs/verify-zip.log"

export XDG_DATA_HOME="$out/isolated-saves/qa"
mkdir -p "$XDG_DATA_HOME"
godot --headless --path "$root" --script res://tests/swiss_full_2m_archive_qa.gd -- --require-full-swiss-archive 2>&1 | tee "$out/logs/full-source-qa.log"
grep -q 'SWISS FULL 2M ARCHIVE QA 18 assertions, 0 failures; source available' "$out/logs/full-source-qa.log"
for name in scripts shaders scenes assets tests addons .godot; do ln -s "$root/$name" "$stage/$name";done
test "$(grep -c '^lights_and_shadows/use_physical_light_units=true$' "$root/project.godot")" = 1
sed 's/^lights_and_shadows\/use_physical_light_units=true$/lights_and_shadows\/use_physical_light_units=false/' "$root/project.godot" > "$stage/project.godot"
diff -u "$root/project.godot" "$stage/project.godot" > "$out/logs/normalized-project.diff" || test "$?" = 1
export LIBGL_ALWAYS_SOFTWARE=1
xvfb-run -a -s '-screen 0 1280x720x24 -nolisten tcp' bash -c '
 set -euo pipefail
 stage="$1";out="$2"
 glxinfo -B | tee "$out/logs/glxinfo.log"
 grep -Eiq "OpenGL renderer string:.*(llvmpipe|softpipe|swrast|software rasterizer)" "$out/logs/glxinfo.log"
 for state in pilot full; do
  export XDG_DATA_HOME="$out/isolated-saves/$state";mkdir -p "$XDG_DATA_HOME"
  extra=();if [[ "$state" == full ]];then extra+=(--swiss-survey-detail-full);fi
  timeout 25m godot --path "$stage" --display-driver x11 --rendering-method gl_compatibility --resolution 1280x720 --audio-driver Dummy --script res://tests/swiss_full_2m_archive_views.gd -- --v04-world-preview --capture-mode --swiss-photo-macro --capture-dir="$out/frames" "${extra[@]}" 2>&1 | tee "$out/logs/native-$state.log"
 done
' -- "$stage" "$out"
for state in pilot full;do
 grep -Eiq 'SWISS FULL SOURCE actual renderer=gl_compatibility .*adapter=.*(llvmpipe|softpipe|swrast|software rasterizer)' "$out/logs/native-$state.log"
 if grep -E 'SCRIPT ERROR:|Parse Error:|SHADER ERROR:' "$out/logs/native-$state.log";then exit 1;fi
 test "$(grep -c 'SWISS FULL SOURCE VIEW .*save=0 ' "$out/logs/native-$state.log")" = 5
done
/usr/bin/python3 "$root/tools/summarize_swiss_full_detail_views.py" "$out"
