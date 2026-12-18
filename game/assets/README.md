# Game Assets — Phase 6 Manifest (mostly PLACEHOLDER)

**Status (2026-12-18):** `game/assets/art_manifest.json` lists **464 entries**:
**462 placeholders** (original project MIT work; **not final art/audio**) and **2 final
third-party OFL fonts** (`Silkscreen-Regular.ttf`, `Sarabun-Regular.ttf`). No copied or
AI-generated art/audio is present. Provenance and hashes are in `docs/ASSET_LICENSES.md`.

## Manifest counts

| Category | Entries | Status | Notes |
| --- | ---: | --- | --- |
| `item_icon` | 141 | placeholder | 32×32 original pixel icons; patched into item `.tres` `icon_ref` |
| `status_icon` | 15 | placeholder | 24×24 original pixel icons; patched into status `.tres` `icon_ref` |
| `ui_icon` | 72 | placeholder | HUD/menu/action/accessibility pixel icons |
| `ui_panel` | 14 | placeholder | 9-slice UI panel/button/frame textures |
| `tileset` | 1 | placeholder | 80×16 flat-colour 5-tile Phase 2 tileset |
| `parallax` | 5 | placeholder | 480×270 biome parallax backgrounds |
| `sprite` | 32 | placeholder | Original player/NPC/enemy/boss sprite sheets |
| `vfx` | 40 | placeholder | Original VFX sprite sheets |
| `sfx` | 119 | placeholder | Synthesized original WAV SFX (UI, world, combat, hazards, weather) |
| `music` | 11 | placeholder | Synthesized original WAV music loops (menu + biomes/boss) |
| `ambience` | 12 | placeholder | Synthesized original WAV ambience loops |
| `font` | 2 | **final** | OFL 1.1 Silkscreen (Latin) + Sarabun (Thai+Latin), with OFL texts |

## Localization catalogs

`game/assets/localization/strings.en.json` and `strings.th.json` contain 1116 keys each
(660 content keys, 416 `ui.*`, 40 `caption.*`). Catalog key parity and placeholder parity
are validated; missing keys fall back to English at runtime and are reported by the validator.
Thai translations are project-drafted and await native-speaker review.

## Regenerating

```sh
python3 tools/generate_phase6_assets.py        # rewrites placeholder assets + manifest + icon_ref fields
python3 tools/generate_phase6_localization.py  # rewrites EN/TH catalogs
```

Generated images/audio are deterministic original programmatic work (PIL drawing, sine/noise
wave synthesis). The font binaries are the only third-party files and keep SIL OFL 1.1.
**All placeholders must be replaced (or explicitly re-scoped/reviewed) before release.**
