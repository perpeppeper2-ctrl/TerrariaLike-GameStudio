#!/usr/bin/env bash
# Reproducible PC export helper for Godot 4.8-stable (Linux x86_64 / Windows x86_64).
# Requires official Godot 4.8-stable export templates installed locally.
# Never fakes build artifacts; exits non-zero with clear diagnostics if prerequisites are missing.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="${1:-linux}"
GODOT_BIN="${GODOT_BIN:-godot}"
TEMPLATE_DIR="${GODOT_TEMPLATE_DIR:-$HOME/.local/share/godot/export_templates/4.8.stable}"
PRESETS_FILE="$ROOT/game/export_presets.cfg"

if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
  echo "BLOCKED: Godot binary not found ('$GODOT_BIN'). Set GODOT_BIN." >&2
  exit 2
fi

case "$TARGET" in
  linux)
    PRESET="Linux x86_64"
    TEMPLATE="$TEMPLATE_DIR/linux_release.x86_64"
    OUT="$ROOT/dist/linux/TerrariaLikeGameStudio.x86_64"
    ;;
  windows)
    PRESET="Windows x86_64"
    TEMPLATE="$TEMPLATE_DIR/windows_release_x86_64.exe"
    OUT="$ROOT/dist/windows/TerrariaLikeGameStudio.exe"
    ;;
  *)
    echo "Usage: $0 [linux|windows]" >&2
    exit 1
    ;;
esac

if [[ ! -f "$TEMPLATE" ]]; then
  echo "BLOCKED: Missing Godot 4.8-stable export template: $TEMPLATE" >&2
  echo "Install official Godot_v4.8-stable_export_templates.tpz into $TEMPLATE_DIR" >&2
  exit 3
fi

if [[ ! -f "$PRESETS_FILE" ]]; then
  echo "BLOCKED: Missing $PRESETS_FILE (gitignored)." >&2
  echo "Copy docs/export_presets.template.cfg to game/export_presets.cfg first." >&2
  exit 4
fi

mkdir -p "$(dirname "$OUT")"
"$GODOT_BIN" --headless --path "$ROOT/game" --export-release "$PRESET" "$OUT"
sha256sum "$OUT"
ls -lh "$OUT"
PCK="${OUT%.*}.pck"
if [[ -f "$PCK" ]]; then
  sha256sum "$PCK"
  ls -lh "$PCK"
fi
