#!/usr/bin/env bash
# Real native Compatibility rendering on an isolated local Xvfb display.
# Authored stage/camera, toggling only actual orthophoto macro material.
# Never publishes or modifies tracked project source.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
repo="$(git -C "$root" rev-parse --show-toplevel)"
out="${1:?pass an empty review evidence directory}"
stage="${2:?pass a separate empty normalized project staging directory}"
mkdir -p "$out" "$stage"
out="$(realpath "$out")";stage="$(realpath "$stage")"
[[ "$stage" != "$root" && "$out" != "$root" ]]
# Avoid mixing prior rendered evidence or overwriting another project.
[[ -z "$(ls -A "$out")" && -z "$(ls -A "$stage")" ]]
mkdir -p "$out/frames" "$out/logs" "$out/isolated-saves"

{
  echo "Source commit: $(git -C "$repo" rev-parse HEAD)"
  echo "Source tree: $(git -C "$repo" rev-parse 'HEAD^{tree}')"
  echo "Engine: $(godot --version)"
  echo "Requested capture: native Compatibility software GL, 1280x720, same camera/light, photo off/on"
  echo "Not a browser capture, not Forward+ GPU acceptance, not a frame-time benchmark"
  echo "SWISSIMAGE data ©swisstopo; source manifest and license preserved."
} > "$out/review-context.txt"
cp "$root/assets/elevation/swiss/photo/swiss_photo_manifest.json" "$out/source-photo-manifest.json"
cp "$root/assets/elevation/swiss/photo/NOTICE.md" "$out/source-photo-NOTICE.md"

# Exact imported resources, not recreated assets. The game project differs
# only by the explicit photometric-units normalization used for Web renderer.
godot --headless --path "$root" --editor --import --quit 2>&1 | tee "$out/logs/import.log"
if grep -E 'SCRIPT ERROR:|Parse Error:|SHADER ERROR:' "$out/logs/import.log"; then exit 1; fi

export XDG_DATA_HOME="$out/isolated-saves/headless"
mkdir -p "$XDG_DATA_HOME"
godot --headless --path "$root" --script res://tests/swiss_photo_macro_qa.gd -- --swiss-photo-macro 2>&1 | tee "$out/logs/macro-qa.log"
grep -q 'SWISS PHOTO MACRO QA 25/25' "$out/logs/macro-qa.log"
godot --headless --path "$root" --script res://tests/swiss_radial_geometry_qa.gd -- --capture-mode --swiss-survey-detail > "$out/logs/radial-before.log" 2>&1
godot --headless --path "$root" --script res://tests/swiss_radial_geometry_qa.gd -- --capture-mode --swiss-survey-detail --swiss-photo-macro > "$out/logs/radial-after.log" 2>&1
grep -q 'SWISS RADIAL GEOMETRY QA 12 assertions, 0 failures' "$out/logs/radial-before.log"
grep -q 'SWISS RADIAL GEOMETRY QA 12 assertions, 0 failures' "$out/logs/radial-after.log"
# Physics/source geometry values are exactly the same in both flag states.
diff -u "$out/logs/radial-before.log" "$out/logs/radial-after.log" > "$out/logs/radial-diff.log"

for name in scripts shaders scenes assets tests addons .godot; do
  ln -s "$root/$name" "$stage/$name"
done
test "$(grep -c '^lights_and_shadows/use_physical_light_units=true$' "$root/project.godot")" = 1
sed 's/^lights_and_shadows\/use_physical_light_units=true$/lights_and_shadows\/use_physical_light_units=false/' "$root/project.godot" > "$stage/project.godot"
diff -u "$root/project.godot" "$stage/project.godot" > "$out/logs/normalized-project.diff" || test "$?" = 1
export XDG_DATA_HOME="$out/isolated-saves/native"
mkdir -p "$XDG_DATA_HOME"
export LIBGL_ALWAYS_SOFTWARE=1
# One Xvfb session and no TCP display transport. Genuine Mesa renderer label
# is collected before the game; fail rather than mislabel a different backend.
xvfb-run -a -s '-screen 0 1280x720x24 -nolisten tcp' bash -c '
  set -euo pipefail
  stage="$1";out="$2"
  glxinfo -B | tee "$out/logs/glxinfo.log"
  grep -Eiq "OpenGL renderer string:.*(llvmpipe|softpipe|swrast|software rasterizer)" "$out/logs/glxinfo.log"
  timeout 20m godot --path "$stage" --display-driver x11 --rendering-method gl_compatibility --resolution 1280x720 --audio-driver Dummy --script res://tests/swiss_photo_macro_views.gd -- --v04-world-preview --capture-mode --capture-dir="$out/frames" 2>&1 | tee "$out/logs/native-game.log"
' -- "$stage" "$out"

grep -Eiq 'SWISS PHOTO actual method=gl_compatibility .*adapter=.*(llvmpipe|softpipe|swrast|software rasterizer)' "$out/logs/native-game.log"
if grep -E 'SCRIPT ERROR:|Parse Error:|SHADER ERROR:' "$out/logs/native-game.log"; then exit 1; fi
test "$(grep -c 'PHOTO VIEW MATCH' "$out/logs/native-game.log")" = 5
test "$(grep -c 'SWISS PHOTO VIEW .*save=0 .*photo=false' "$out/logs/native-game.log")" = 5
test "$(grep -c 'SWISS PHOTO VIEW .*save=0 .*photo=true' "$out/logs/native-game.log")" = 5
/usr/bin/python3 "$root/tools/summarize_swiss_photo_views.py" "$out"
# Do not upload empty private profile state: actual logs/frames are sufficient.
