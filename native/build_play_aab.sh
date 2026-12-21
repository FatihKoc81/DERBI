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
# Patch the isolated Play staging directory only: the normal settings/menu source stays unchanged.
menu = root / "scripts/main_menu.gd"
menu_text = menu.read_text()
anchor = '\tupdate_btn.name = "update_btn"\n'
if menu_text.count(anchor) != 1:
    raise SystemExit("Could not locate the DERBİ settings footer")
menu_text = menu_text.replace(anchor, anchor + """
	var privacy_policy_btn := _button(vb2, "Gizlilik Politikası", func(): OS.shell_open("https://fk-game-gizlilik.bluechipmunk4.chatgpt.site/derbi/"), 720)
	privacy_policy_btn.name = "privacy_policy_btn"
	update_btn.focus_neighbor_bottom = update_btn.get_path_to(privacy_policy_btn)
	privacy_policy_btn.focus_neighbor_top = privacy_policy_btn.get_path_to(update_btn)
""".lstrip("\n"), 1)
menu.write_text(menu_text)
(root / "scripts/_validate_play_privacy.gd").write_text('''extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var menu = load("res://scenes/MainMenu.tscn").instantiate()
	root.add_child(menu)
	menu.show_page("settings")
	await process_frame
	var policy := menu.find_child("privacy_policy_btn", true, false) as Button
	if policy == null or not policy.is_visible_in_tree() or policy.text != "Gizlilik Politikası" or policy.pressed.get_connections().is_empty():
		printerr("DERBI Play privacy link missing from Settings")
		quit(1)
		return
	if menu.update_btn.get_node_or_null(menu.update_btn.focus_neighbor_bottom) != policy:
		printerr("DERBI Play privacy link is not reachable by controller")
		quit(1)
		return
	print("DERBI Play privacy link: visible, connected and controller-reachable")
	quit()
''')
(root / "scripts/validate.gd").unlink(missing_ok=True)
assert "REQUEST_INSTALL_PACKAGES" not in preset.read_text()
assert "package/unique_name=\"com.derbi.mobile\"" in preset.read_text()
PY
"$godot_bin" --headless --editor --path "$work/project" --import
"$godot_bin" --headless --path "$work/project" --script res://scripts/_validate_play_privacy.gd
rm -f "$work/project/scripts/_validate_play_privacy.gd" "$work/project/scripts/_validate_play_privacy.gd.uid"
"$godot_bin" --headless --path "$work/project" --install-android-build-template --export-release "Android Play" "$output"
test -s "$output"
unzip -tq "$output"
if [[ "$signed" == true ]]; then
  jarsigner -verify "$output"
else
  echo "Unsigned Android App Bundle (validation only; not accepted by Play Console)"
fi
