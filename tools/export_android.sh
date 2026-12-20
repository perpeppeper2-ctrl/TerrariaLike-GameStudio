#!/usr/bin/env bash
# Reproducible Android arm64-v8a APK export for Godot 4.8-stable, without the
# Godot editor: builds the PCK with tools/pack_pck.gd and assembles/signs the
# official Android release template with tools/build_android_apk.py.
# Requires official Godot 4.8-stable Android export templates, Python 3,
# apksigner + a JDK on PATH, and release signing supplied strictly via
# environment variables (never committed).
# Usage:
#   GODOT_ANDROID_KEYSTORE_RELEASE_PATH=/secure/path/release.p12 \
#   GODOT_ANDROID_KEYSTORE_RELEASE_USER=alias \
#   GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD='...' \
#   tools/export_android.sh [apk|aab]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FORMAT="${1:-apk}"
case "$FORMAT" in
  apk)
    OUT="$ROOT/dist/android/TerrariaLikeGameStudio-arm64-v8a.apk"
    ;;
  aab)
    # AAB export requires the Gradle project export inside the Godot editor,
    # which is not available through this headless pipeline.
    echo "BLOCKED: AAB export needs the Godot editor Gradle exporter; use the apk target." >&2
    exit 10
    ;;
  *)
    echo "Usage: $0 [apk|aab]" >&2
    exit 1
    ;;
esac

GODOT_BIN="${GODOT_BIN:-godot}"
TEMPLATE_DIR="${GODOT_TEMPLATE_DIR:-$HOME/.local/share/godot/export_templates/4.8.stable}"
PRESETS_FILE="$ROOT/game/export_presets.cfg"
TEMPLATE="$TEMPLATE_DIR/android_release.apk"

if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
  echo "BLOCKED: Godot binary not found ('$GODOT_BIN'). Set GODOT_BIN." >&2
  exit 2
fi

if [[ ! -f "$TEMPLATE" ]]; then
  echo "BLOCKED: Missing Godot 4.8-stable Android export template in $TEMPLATE_DIR" >&2
  exit 3
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "BLOCKED: python3 not found." >&2
  exit 4
fi
if ! command -v java >/dev/null 2>&1 || ! command -v apksigner >/dev/null 2>&1; then
  echo "BLOCKED: java/apksigner not found in PATH." >&2
  exit 4
fi

if [[ ! -f "$PRESETS_FILE" ]]; then
  echo "BLOCKED: Missing $PRESETS_FILE (gitignored)." >&2
  echo "Copy docs/export_presets.template.cfg to game/export_presets.cfg first." >&2
  exit 5
fi

for var in GODOT_ANDROID_KEYSTORE_RELEASE_PATH GODOT_ANDROID_KEYSTORE_RELEASE_USER GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD; do
  if [[ -z "${!var:-}" ]]; then
    echo "BLOCKED: Missing required signing env var: $var" >&2
    exit 6
  fi
done

if [[ ! -f "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH" ]]; then
  echo "BLOCKED: Keystore file not found at GODOT_ANDROID_KEYSTORE_RELEASE_PATH." >&2
  exit 7
fi

PCK="$ROOT/dist/pck/TerrariaLikeGameStudio.pck"
mkdir -p "$ROOT/dist/pck" "$(dirname "$OUT")"
python3 "$ROOT/tools/gen_class_cache.py"
PCK_OUT="$PCK" "$GODOT_BIN" --headless --path "$ROOT/game" --script "$ROOT/tools/pack_pck.gd"
python3 "$ROOT/tools/build_android_apk.py" --template "$TEMPLATE" --pck "$PCK" \
  --presets "$PRESETS_FILE" --preset "Android arm64-v8a APK" --out "$OUT"
ls -lh "$OUT"
