#!/usr/bin/env bash
# Reproducible PC export helper for Godot 4.8-stable (Linux x86_64 / Windows x86_64).
# Assembles the official Godot release template with the project PCK built by
# tools/pack_pck.gd (works with a headless engine, no editor process required).
# Requires official Godot 4.8-stable export templates installed locally.
# Never fakes build artifacts; exits non-zero with clear diagnostics if prerequisites are missing.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="${1:-linux}"
GODOT_BIN="${GODOT_BIN:-godot}"
TEMPLATE_DIR="${GODOT_TEMPLATE_DIR:-$HOME/.local/share/godot/export_templates/4.8.stable}"
PRESETS_FILE="$ROOT/game/export_presets.cfg"

if ! command -v python3 >/dev/null 2>&1; then
  echo "BLOCKED: python3 not found (needed for tools/gen_class_cache.py)." >&2
  exit 2
fi
if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
  echo "BLOCKED: Godot binary not found ('$GODOT_BIN'). Set GODOT_BIN." >&2
  exit 2
fi

case "$TARGET" in
  linux)
    TEMPLATE="$TEMPLATE_DIR/linux_release.x86_64"
    OUT_DIR="$ROOT/dist/linux"
    OUT="$OUT_DIR/TerrariaLikeGameStudio.x86_64"
    ;;
  windows)
    TEMPLATE="$TEMPLATE_DIR/windows_release_x86_64.exe"
    OUT_DIR="$ROOT/dist/windows"
    OUT="$OUT_DIR/TerrariaLikeGameStudio.exe"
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

PCK="$ROOT/dist/pck/TerrariaLikeGameStudio.pck"
mkdir -p "$OUT_DIR" "$(dirname "$PCK")"
python3 "$ROOT/tools/gen_class_cache.py"
PCK_OUT="$PCK" "$GODOT_BIN" --headless --path "$ROOT/game" --script "$ROOT/tools/pack_pck.gd"
cp "$TEMPLATE" "$OUT"
chmod +x "$OUT" 2>/dev/null || true
cp "$PCK" "$OUT_DIR/TerrariaLikeGameStudio.pck"
sha256sum "$OUT" "$OUT_DIR/TerrariaLikeGameStudio.pck"
ls -lh "$OUT" "$OUT_DIR/TerrariaLikeGameStudio.pck"
