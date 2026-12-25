#!/usr/bin/env bash
# User-space, version- and checksum-pinned installation for the existing runner.
set -euo pipefail
version=4.8-stable
base=https://github.com/godotengine/godot-builds/releases/download/$version
bin_dir=${GODOT_CI_BIN:-$HOME/.local/bin}
templates=${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.8.stable
mkdir -p "$bin_dir" "$templates"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
editor=Godot_v4.8-stable_linux.x86_64.zip
archive=Godot_v4.8-stable_export_templates.tpz
if [[ ! -x "$bin_dir/godot" ]] || ! "$bin_dir/godot" --version | grep -q '^4\.8\.stable\.'; then
  curl -fsSL --retry 3 "$base/$editor" -o "$work/$editor"
  (cd "$work"; echo 'df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893  Godot_v4.8-stable_linux.x86_64.zip' | sha256sum -c -)
  unzip -q "$work/$editor" -d "$work"
  install -m755 "$work/Godot_v4.8-stable_linux.x86_64" "$bin_dir/godot"
fi
files=(version.txt web_nothreads_release.zip web_nothreads_debug.zip linux_release.x86_64 windows_release_x86_64.exe)
# The independent Apple Silicon packaging job can avoid unnecessary binaries.
if [[ ${GODOT_CI_MACOS_ONLY:-0} == 1 ]]; then files=(version.txt macos.zip); fi
missing=0
for file in "${files[@]}"; do [[ -s "$templates/$file" ]] || missing=1; done
if [[ $missing == 1 ]]; then
  curl -fsSL --retry 3 "$base/$archive" -o "$work/$archive"
  (cd "$work"; echo 'b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78  Godot_v4.8-stable_export_templates.tpz' | sha256sum -c -)
  for file in "${files[@]}"; do unzip -p "$work/$archive" "templates/$file" > "$templates/$file"; done
  if [[ -f "$templates/linux_release.x86_64" ]]; then chmod +x "$templates/linux_release.x86_64"; fi
fi
"$bin_dir/godot" --version
if [[ -n ${GITHUB_PATH:-} ]]; then echo "$bin_dir" >> "$GITHUB_PATH"; fi
