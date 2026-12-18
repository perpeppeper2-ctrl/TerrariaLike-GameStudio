#!/usr/bin/env bash
# Reproducible Android arm64-v8a export helper for Godot 4.8-stable.
# Requires official Godot 4.8-stable Android export templates, OpenJDK, Android SDK,
# and release signing supplied strictly via environment variables (never committed).
# Usage:
#   GODOT_ANDROID_KEYSTORE_RELEASE_PATH=/secure/path/release.keystore \
#   GODOT_ANDROID_KEYSTORE_RELEASE_USER=alias \
#   GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD='...' \
#   tools/export_android.sh [apk|aab]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FORMAT="${1:-apk}"
case "$FORMAT" in
  apk)
    PRESET="Android arm64-v8a APK"
    OUT="$ROOT/dist/android/TerrariaLikeGameStudio-arm64-v8a.apk"
    ;;
  aab)
    PRESET="Android arm64-v8a AAB"
    OUT="$ROOT/dist/android/TerrariaLikeGameStudio-arm64-v8a.aab"
    ;;
  *)
    echo "Usage: $0 [apk|aab]" >&2
    exit 1
    ;;
esac

GODOT_BIN="${GODOT_BIN:-godot}"
TEMPLATE_DIR="${GODOT_TEMPLATE_DIR:-$HOME/.local/share/godot/export_templates/4.8.stable}"
PRESETS_FILE="$ROOT/game/export_presets.cfg"
ANDROID_SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"

if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
  echo "BLOCKED: Godot binary not found ('$GODOT_BIN'). Set GODOT_BIN." >&2
  exit 2
fi

if [[ ! -d "$TEMPLATE_DIR" ]] || [[ ! -f "$TEMPLATE_DIR/android_release.apk" ]]; then
  echo "BLOCKED: Missing Godot 4.8-stable Android export template in $TEMPLATE_DIR" >&2
  exit 3
fi

if [[ "$FORMAT" == "aab" ]] && [[ ! -f "$TEMPLATE_DIR/android_source.zip" ]]; then
  echo "BLOCKED: Missing Godot 4.8-stable android_source.zip required for Gradle/AAB export in $TEMPLATE_DIR" >&2
  exit 3
fi

if ! command -v java >/dev/null 2>&1; then
  echo "BLOCKED: Java (OpenJDK 17/21) not found in PATH." >&2
  exit 4
fi

if [[ -z "$ANDROID_SDK" ]] || [[ ! -d "$ANDROID_SDK" ]]; then
  echo "BLOCKED: ANDROID_HOME / ANDROID_SDK_ROOT not configured." >&2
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

mkdir -p "$(dirname "$OUT")"
"$GODOT_BIN" --headless --path "$ROOT/game" --export-release "$PRESET" "$OUT"
sha256sum "$OUT"
ls -lh "$OUT"
