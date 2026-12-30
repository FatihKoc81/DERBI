#!/usr/bin/env bash
# DERBİ Godot 4.5 Android APK dışa aktarımı (3.28: yayın şablonu; hata ayıklama şablonu GDScript'i yavaşlatıyordu) (F-SPEED ile aynı akış).
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT="$ROOT_DIR/native"
OUTPUT_APK="$ROOT_DIR/DERBI-Android.apk"
GODOT_BIN="${GODOT_BIN:-godot}"
ANDROID_HOME="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
KEYSTORE="${DERBI_KEYSTORE:-$HOME/.android/derbi-debug.keystore}"
# 3.30: test APK'sı ayrı uygulama (com.derbi.mobile.test) ve kendi test anahtarıyla imzalanır; takma ad/parola ortamdan
KEY_ALIAS="${DERBI_KEY_ALIAS:-derbidebug}"
KEY_PASS="derbi-ci-debug"
if [[ -n "${DERBI_KEY_PASS_FILE:-}" ]]; then KEY_PASS="$(cat "$DERBI_KEY_PASS_FILE")"; fi
EXPECT_PACKAGE="${DERBI_EXPECT_PACKAGE:-}"
RUNNER_TEMP="${RUNNER_TEMP:-/tmp}"

command -v "$GODOT_BIN" >/dev/null || { echo "Godot 4 yok" >&2; exit 2; }
command -v java >/dev/null || { echo "Java yok" >&2; exit 2; }
[[ -n "$ANDROID_HOME" && -d "$ANDROID_HOME" ]] || { echo "ANDROID_HOME geçersiz: $ANDROID_HOME" >&2; exit 2; }
[[ -s "$KEYSTORE" ]] || { echo "İmza anahtarı yok: $KEYSTORE" >&2; exit 2; }

PRESET_CODE="$(grep '^version/code=' "$PROJECT/export_presets.cfg" | head -1 | cut -d= -f2)"
GAME_CODE="$(grep '^const VERSION_CODE := ' "$PROJECT/scripts/game_state.gd" | awk '{print $4}')"
[[ "$PRESET_CODE" == "$GAME_CODE" ]] || { echo "Sürüm uyuşmuyor: export $PRESET_CODE, oyun $GAME_CODE" >&2; exit 2; }

VERSION_DIR="$("$GODOT_BIN" --version | sed 's/\.official.*//')"
TEMPLATE_DIR="$HOME/.local/share/godot/export_templates/$VERSION_DIR"
mkdir -p "$TEMPLATE_DIR"
if [[ ! -s "$TEMPLATE_DIR/android_debug.apk" || ! -s "$TEMPLATE_DIR/android_source.zip" ]]; then
  TPZ="$RUNNER_TEMP/godot-templates.tpz"
  curl -fsSL "https://github.com/godotengine/godot/releases/download/4.5.1-stable/Godot_v4.5.1-stable_export_templates.tpz" -o "$TPZ"
  unzip -oq "$TPZ" "templates/android_*" -d "$RUNNER_TEMP/godot-templates"
  cp "$RUNNER_TEMP/godot-templates/templates/"android_* "$TEMPLATE_DIR/"
  echo "$VERSION_DIR" > "$TEMPLATE_DIR/version.txt"
fi

# The TV launcher category is supported by Godot 4.5.1 only with its Gradle template.
# Set up the Test package's own build tree; Android Play AAB script remains untouched.
if [[ "$(grep '^gradle_build/use_gradle_build=' "$PROJECT/export_presets.cfg" | head -1 | cut -d= -f2)" == true ]]; then
  rm -rf "$PROJECT/android/build"
  mkdir -p "$PROJECT/android/build"
  unzip -oq "$TEMPLATE_DIR/android_source.zip" -d "$PROJECT/android/build"
  echo "$VERSION_DIR" > "$PROJECT/android/.build_version"
  touch "$PROJECT/android/build/.gdignore"
  BDIR="$PROJECT/android/build"
  test -f "$BDIR/AndroidManifest.xml"
  cp "$PROJECT/prepare_tv_manifest.py" "$BDIR/derbi-tv-manifest.py"
  # Activity hook uses the exact pinned Godot 4.5.1 Java API and keeps real device IDs.
  APPDIR="$BDIR/src/com/godot/game"
  test -f "$APPDIR/GodotApp.java"
  cp "$PROJECT/android_tv/GamepadKeyRouter.java" "$APPDIR/GamepadKeyRouter.java"
  cp "$PROJECT/android_tv/TvRendererPolicy.java" "$APPDIR/TvRendererPolicy.java"
  python3 - "$APPDIR/GodotApp.java" <<'PYAPP'
import sys
from pathlib import Path
p = Path(sys.argv[1])
s = p.read_text()
assert "public class GodotApp extends GodotActivity" in s
assert "dispatchKeyEvent(" not in s
assert "public void onCreate(Bundle savedInstanceState) {" in s
s = s.replace("public void onCreate(Bundle savedInstanceState) {",
    "public void onCreate(Bundle savedInstanceState) {\n        TvRendererPolicy.apply(this);", 1)
at = s.rfind("}")
assert at > 0
hook = """
    @Override
    public boolean dispatchKeyEvent(android.view.KeyEvent event) {
        boolean audit = false;
        String[] args = getIntent().getStringArrayExtra("command_line_params");
        if (args != null) for (String arg : args) {
            if ("--derbi-pad-audit".equals(arg)) audit = true;
        }
        if (GamepadKeyRouter.route(getGodot(), event, audit)) return true;
        return super.dispatchKeyEvent(event);
    }
"""
p.write_text(s[:at] + hook + s[at:])
PYAPP
  python3 "$BDIR/derbi-tv-manifest.py" base "$BDIR/AndroidManifest.xml"
  # A drawable 320x180 px TV banner based only on existing DERBİ logo, not generic icon.
  mkdir -p "$BDIR/res/drawable-xhdpi"
  convert -size 320x180 gradient:'#112242-#030811' \
    \( "$PROJECT/assets/logo_cut.png" -resize 160x160 \) \
    -gravity center -compose over -composite "PNG32:$BDIR/res/drawable-xhdpi/derbi_tv_banner.png"
  test "$(identify -format '%wx%h' "$BDIR/res/drawable-xhdpi/derbi_tv_banner.png")" = 320x180
  # The exporter writes src/release/AndroidManifest.xml immediately before invoking gradlew.
  # Patch that generated XML before Gradle merges it, retaining all package/signing metadata.
  mv "$BDIR/gradlew" "$BDIR/gradlew.godot"
  cat > "$BDIR/gradlew" <<'WRAPPER'
#!/usr/bin/env bash
set -euo pipefail
BDIR="$(cd "$(dirname "$0")" && pwd)"
python3 "$BDIR/derbi-tv-manifest.py" generated "$BDIR/src/release/AndroidManifest.xml"
exec "$BDIR/gradlew.godot" "$@"
WRAPPER
  chmod +x "$BDIR/gradlew" "$BDIR/gradlew.godot"
fi

# Explicit isolated Test opt-in build only. No stock build or production package injection.
if [[ "${FK_PRESENCE_TEST_BUILD:-}" == 1 ]]; then
  if [[ "${FK_PRESENCE_COMPILE_WITHOUT_CONFIG:-}" == 1 ]]; then
    python3 "$PROJECT/fk_presence/patch_generated.py" derbi "$PROJECT/android/build" --compile-without-config
  else
    [[ -f "${FK_PRESENCE_PRIVATE_CONFIG:-}" ]] || { echo "Private verified Test config absent" >&2; exit 2; }
    python3 "$PROJECT/fk_presence/patch_generated.py" derbi "$PROJECT/android/build" "$FK_PRESENCE_PRIVATE_CONFIG"
  fi
fi
CONFIG_DIR="$HOME/.config/godot"
mkdir -p "$CONFIG_DIR"
JAVA_HOME_PATH="$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")"
cat > "$CONFIG_DIR/editor_settings-4.tres" <<EOS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/java_sdk_path = "$JAVA_HOME_PATH"
export/android/debug_keystore = "$KEYSTORE"
export/android/debug_keystore_user = "$KEY_ALIAS"
export/android/debug_keystore_pass = "$KEY_PASS"
EOS

export ANDROID_HOME ANDROID_SDK_ROOT="$ANDROID_HOME" JAVA_HOME="$JAVA_HOME_PATH"
export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$KEYSTORE"
export GODOT_ANDROID_KEYSTORE_DEBUG_USER="$KEY_ALIAS"
export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD="$KEY_PASS"
# Yayın dışa aktarımı aynı anahtarla imzalanır (telefondaki eski sürümün üstüne güncelleme olarak kurulur)
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEYSTORE"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$KEY_ALIAS"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$KEY_PASS"

"$GODOT_BIN" --headless --editor --path "$PROJECT" --import
"$GODOT_BIN" --headless --path "$PROJECT" --export-release "Android" "$OUTPUT_APK"
test -s "$OUTPUT_APK"
APKSIGNER="$(find "$ANDROID_HOME/build-tools" -type f -name apksigner | sort -V | tail -n 1)"
[[ -n "$APKSIGNER" ]] && "$APKSIGNER" verify --print-certs "$OUTPUT_APK"
ls -l "$OUTPUT_APK"
AAPT="$(find "$ANDROID_HOME/build-tools" -type f -name aapt | sort -V | tail -n 1)"
if [[ -n "$AAPT" ]]; then
  # aapt Godot bildiriminde bir öznitelik için uyarı verip sıfır olmayan kodla çıkıyor; çıktıyı bir kez alıp onu denetle
  BADGING="$("$AAPT" dump badging "$OUTPUT_APK" 2>/dev/null || true)"
  grep -E "^package:|^application-label:" <<<"$BADGING" || true
  "$AAPT" dump xmltree "$OUTPUT_APK" AndroidManifest.xml 2>/dev/null | grep -iE "authorities" || true
  if [[ -n "$EXPECT_PACKAGE" ]]; then
    grep -q "^package: name='$EXPECT_PACKAGE'" <<<"$BADGING" || { echo "APK paket adı $EXPECT_PACKAGE değil" >&2; exit 3; }
  fi
fi
echo "APK_PATH=$OUTPUT_APK"
