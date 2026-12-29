#!/usr/bin/env bash
# Held installer for a macOS arm64 iPad native review. No signing material.
set -euo pipefail
[[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]] || { echo "macOS Apple Silicon runner required"; exit 2; }
command -v xcodebuild >/dev/null
command -v xcrun >/dev/null
sdk="$(xcrun --sdk iphoneos --show-sdk-version)"
major="${sdk%%.*}"
[[ "$major" =~ ^[0-9]+$ && "$major" -ge 26 ]] || { echo "iPhoneOS SDK 26+ required; found $sdk"; exit 2; }
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-path
root="${GODOT_IOS_ROOT:?set GODOT_IOS_ROOT to fresh private build directory}"
mkdir -p "$root"
root="$(cd "$root" && pwd -P)"
if [[ -e "$root/Godot.app" ]]; then echo "Refusing to overwrite an existing editor"; exit 2; fi
version=4.8-stable
base="https://github.com/godotengine/godot-builds/releases/download/$version"
editor=Godot_v4.8-stable_macos.arm64.zip
templates=Godot_v4.8-stable_export_templates.tpz
epin=dfeed8673bc0795672fd895cec7ec0b0a7fe11185b1bff75cfe9883af6f1868a
tpin=b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78
work="$(mktemp -d "$root/download.XXXXXX")"
trap 'rm -rf "$work"' EXIT
curl -fLSs --retry 2 --max-time 1800 "$base/$editor" -o "$work/$editor"
[[ "$(stat -f %z "$work/$editor")" == 66346009 ]]
(cd "$work"; printf '%s  %s\n' "$epin" "$editor" | shasum -a 256 -c -)
ditto -x -k "$work/$editor" "$work/editor"
find "$work/editor" -type f -path '*/Contents/MacOS/Godot' -print > "$work/editor-candidates"
[[ "$(wc -l < "$work/editor-candidates" | tr -d ' ')" == 1 ]]
found="$(cat "$work/editor-candidates")"
app="$(dirname "$(dirname "$(dirname "$found")")")"
ditto "$app" "$root/Godot.app"
godot="$root/Godot.app/Contents/MacOS/Godot"
[[ -x "$godot" && "$("$godot" --version)" == "4.8.stable.official.6b1d9928d" ]]
# Standard macOS Godot data directory; never replace an existing unmanaged template.
dest="$HOME/Library/Application Support/Godot/export_templates/4.8.stable"
mkdir -p "$dest"
stamp="$dest/.tire-chaos-ios-template-verified"
if [[ -e "$dest/ios.zip" || -e "$stamp" ]]; then
  echo "Existing iOS template/stamp; use a fresh isolated macOS CI account rather than overwrite or trust an unmanaged cache"
  exit 2
fi
curl -fLSs --retry 2 --max-time 1800 "$base/$templates" -o "$work/$templates"
[[ "$(stat -f %z "$work/$templates")" == 1351038273 ]]
(cd "$work"; printf '%s  %s\n' "$tpin" "$templates" | shasum -a 256 -c -)
unzip -p "$work/$templates" templates/ios.zip > "$work/ios.zip"
unzip -p "$work/$templates" templates/version.txt > "$work/version.txt"
test -s "$work/ios.zip"; test -s "$work/version.txt"
[[ "$(tr -d '\r\n' < "$work/version.txt")" == 4.8.stable ]]
if [[ -e "$dest/version.txt" ]]; then cmp "$work/version.txt" "$dest/version.txt"; else install -m644 "$work/version.txt" "$dest/version.txt"; fi
install -m644 "$work/ios.zip" "$dest/ios.zip"
expected="$(shasum -a 256 "$dest/ios.zip" | awk '{print $1}')"
printf '%s\n%s\n' "$expected" "$tpin" > "$stamp"
"$godot" --version
shasum -a 256 "$dest/ios.zip"
mkdir -p "$root/bin"
ln -s "$godot" "$root/bin/godot"
if [[ -n ${GITHUB_PATH:-} ]]; then printf '%s\n' "$root/bin" >> "$GITHUB_PATH"; fi
