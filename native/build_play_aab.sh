#!/usr/bin/env bash
# Isolated Play variant. Does not touch the installed sideload APK, its updater, or its key.
set -Eeuo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
godot_bin="$(command -v "${GODOT_BIN:-godot}")"
java_home="${JAVA_HOME:-$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")}"
sdk="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}"
[[ -d "$sdk/platforms/android-36" && -d "$sdk/build-tools/36.1.0" ]] || { echo "Android SDK 36 and Build Tools 36.1.0 needed" >&2; exit 2; }
[[ "$("$godot_bin" --version)" == 4.6.3.stable* ]] || { echo "Godot 4.6.3 stable and matching Android templates needed" >&2; exit 2; }
output="$(realpath -m "${1:-$repo/DERBI-Play.aab}")"
mkdir -p "$(dirname "$output")"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export XDG_CONFIG_HOME="$work/config"
mkdir -p "$XDG_CONFIG_HOME/godot"
cat > "$XDG_CONFIG_HOME/godot/editor_settings-4.6.tres" <<CONFIG
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$sdk"
export/android/java_sdk_path = "$java_home"
CONFIG
cp "$XDG_CONFIG_HOME/godot/editor_settings-4.6.tres" "$XDG_CONFIG_HOME/godot/editor_settings-4.tres"
export ANDROID_HOME="$sdk" ANDROID_SDK_ROOT="$sdk" JAVA_HOME="$java_home"
mkdir -p "$work/project"
tar -C "$repo/native" --exclude=.godot --exclude=android/build --exclude=.git -cf - . | tar -xf - -C "$work/project"
signed=false
if [[ -n "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}${GODOT_ANDROID_KEYSTORE_RELEASE_USER:-}${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:-}" ]]; then
  [[ -s "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:?}" && -n "${GODOT_ANDROID_KEYSTORE_RELEASE_USER:?}" && -n "${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:?}" ]] || exit 2
  signed=true
fi
python3 - "$work/project" "$signed" <<'PY'
from pathlib import Path
import re
import sys
root = Path(sys.argv[1])
preset = root / "export_presets.cfg"
s = preset.read_text()
def change(key, value):
    global s
    s, count = re.subn(r"(?m)^" + re.escape(key) + r"=.*$", lambda _: f"{key}={value}", s)
    if count != 1:
        raise SystemExit(f"Unexpected export preset: {key}")
change("name", '"Android Play"')
change("export_path", '"../DERBI-Play.aab"')
change("custom_features", '"play_store"')
change("gradle_build/use_gradle_build", "true")
change("gradle_build/export_format", "1\ngradle_build/target_sdk=\"36\"")
change("permissions/custom_permissions", "PackedStringArray()")
change("package/signed", sys.argv[2])
preset.write_text(s)
updater = root / "scripts/updater.gd"
updater.write_text('''class_name Updater
extends CanvasLayer

signal closed

func check_manual() -> void:
	OS.shell_open("https://play.google.com/store/apps/details?id=com.derbi.mobile")
	closed.emit()

func is_open() -> bool:
	return false
''')
(root / "scripts/validate.gd").unlink(missing_ok=True)
assert "REQUEST_INSTALL_PACKAGES" not in preset.read_text()
assert "package/unique_name=\"com.derbi.mobile\"" in preset.read_text()
PY
"$godot_bin" --headless --editor --path "$work/project" --import
"$godot_bin" --headless --path "$work/project" --install-android-build-template --export-release "Android Play" "$output"
test -s "$output"
unzip -tq "$output"
if [[ "$signed" == true ]]; then
  jarsigner -verify "$output"
else
  echo "Unsigned Android App Bundle (validation only; not accepted by Play Console)"
fi
