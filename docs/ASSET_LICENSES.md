# Asset License Registry

**Status:** Phase 9 release audit (2026-12-19) — registry still covers **464 manifest entries = 462 generated placeholders** (original project MIT work, not final art/audio) + **2 final OFL fonts** (Silkscreen, Sarabun). No production/final art or music exists yet; **release is BLOCKED** until placeholders are replaced, and this registry must be updated before any asset is replaced, re-licensed, or shipped.

## Rules

1. Every asset used by the game (sprites, tilesets, backgrounds, UI, fonts, music, SFX, icons, data, shaders) must have a row here with its source, author, license, and proof (URL or file reference).
2. Allowed by default: original project work released under MIT; CC0; CC-BY with attribution recorded (compatible with MIT distribution); SIL OFL for fonts; other licenses reviewed case-by-case.
3. Not allowed without explicit license review: ripped/copied assets from other games, unattributed AI generations with unclear training/output terms, "free for personal use" only, non-commercial-only assets, or assets with missing provenance.
4. Concept/reference images (including images shared in chat) are **not** automatically game assets. They are visual references only and must not be committed under `game/assets/` or shipped unless provenance and license are confirmed.
5. Placeholder art must be marked `PLACEHOLDER` and tracked until replaced.
6. Git history is public; never commit assets you cannot redistribute.

## Asset registry

| Asset ID / path | Type | Author / source | License | Proof / notes | Status |
| --- | --- | --- | --- | --- | --- |
| `game/assets/tilesets/PLACEHOLDER_tileset.png` | Placeholder tileset (80×16 PNG; 5 flat-colour 16×16 tiles: transparent, grass, dirt, stone, wood) | Original project work generated for Phase 2 (see `game/assets/README.md`) | MIT (project) | Created 2026-12-16 from flat colour values via Python; not copied from any game; **not final art** — replace before release | PLACEHOLDER |
| `game/assets/{icons,ui,vfx,backgrounds,sprites,audio,tilesets}/…` — 462 entries in `game/assets/art_manifest.json` (item_icon 141, status_icon 15, ui_icon 72, ui_panel 14, tileset 1, parallax 5, sprite 32, vfx 40, sfx 119, music 11, ambience 12) | Generated original development pixel art, 9-slice UI panels, VFX/parallax/sprite sheets, and synthesized WAV SFX/music/ambience | Original project work; generated deterministically by `tools/generate_phase6_assets.py` (PIL + Python `wave`/math synthesis) | MIT (project) | Deterministic programmatic generation from original palettes/shapes/waveforms; no external images/audio/AI-generated art; every entry has `status: "placeholder"`, `license: "MIT (original project work)"`, and provenance `source_proof` in the manifest; **not final art/audio** — replace before release | PLACEHOLDER |
| `game/assets/localization/strings.en.json` and `strings.th.json` (1116 keys each) | Original UI/content/caption text catalogs (EN + TH) | Original project text drafted via `tools/generate_phase6_localization.py` and hand-authored templates | MIT (project) | Same key set in both locales; no copied external IP; Thai translations are project-drafted and **await native-speaker review**; not quoted from other games | TEXT (Thai review pending) |

## Third-party asset dependencies (fonts)

| Asset file | Family / coverage | Author | License | Source / proof | SHA-256 (committed file) | Status |
| --- | --- | --- | --- | --- | --- | --- |
| `game/assets/fonts/Silkscreen-Regular.ttf` + `Silkscreen-OFL.txt` | Silkscreen Regular; Latin pixel UI font only (no Thai glyphs) | The Silkscreen Project Authors | SIL Open Font License 1.1 | Downloaded from Google Fonts `ofl/silkscreen` (`https://github.com/google/fonts/tree/main/ofl/silkscreen`); OFL 1.1 license text committed beside the font; selected via `GameUI` for Latin text | `c845473330b94c2079ce9af01c51ac8ba2d99c24f4d14c039843bbb8e642ebd8` (TTF), `86c5e9c9382cdcc5948704fdfe60f2aa164a719746931219a42736ecd9cefbd3` (OFL text) | FINAL (third-party, OFL; registered in manifest) |
| `game/assets/fonts/Sarabun-Regular.ttf` + `Sarabun-OFL.txt` | Sarabun Regular; Thai + Latin UI font and fallback | The Sarabun Project Authors | SIL Open Font License 1.1 | Downloaded from Google Fonts `ofl/sarabun` (`https://github.com/google/fonts/tree/main/ofl/sarabun`); OFL 1.1 license text committed beside the font; selected via `GameUI` for `th` and as Latin fallback | `226d4f368fbc0457990ddef2692679badfd2c1a4e89e5ac4d43c10ba7743b2f1` (TTF), `b26cae1321380296ba8311b632a397d5eac11b47197f9d0aa0b9310f1531ad60` (OFL text) | FINAL (third-party, OFL; registered in manifest) |

These two fonts are the only `status: "final"` manifest entries (2 of 464). All other 462 entries remain `status: "placeholder"`. Rendered Thai/Latin glyph shaping and layout expansion are not visually verified in the headless environment.

## Third-party code dependencies

| Dependency | Version | Purpose | License | Source | Status |
| --- | --- | --- | --- | --- | --- |
| Godot Engine | 4.8-stable (official, non-mono) | Game engine | MIT | https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_linux.arm64.zip — downloaded 2026-12-16; archive SHA-512 verified against release `SHA512-SUMS.txt`, extracted binary SHA-512 recorded (hashes and commands in `docs/PHASE_2_REPORT.md`); binary lives outside the repository | Verified headless on this device; not committed |

No npm/pip/game addon dependencies are used by the game at this time. Python tooling uses only the standard library, except the development-time placeholder generator `tools/generate_phase6_assets.py`, which uses Pillow (`PIL`) only to write placeholder PNGs; Pillow is not shipped with the game. `tools/validate_release.py` audits this dependency set. The OpenCode agent/skill files are project instructions, not shipped game code. The Ponytail skill principle referenced by the project brief is an engineering guideline; no third-party skill files were copied into this repository.

## Phase 9 release audit (2026-12-19)

- **Manifest/registry counts:** 464 manifest entries = 462 `placeholder` + 2 `final`; every entry has `status`, `license`, `author`, `source_proof`, and a resolvable `res://` path. The two OFL `.txt` license files are font sidecars in the registry table, not manifest entries. `tools/validate_release.py` enforces these facts.
- **Font SHA-256 re-verification:** both committed OFL fonts and their committed OFL license texts match the four SHA-256 values in the table above (checked by `tools/validate_release.py`).
- **Third-party code/dependencies:** Godot Engine `4.8-stable` (MIT, outside git) is the only runtime engine dependency; no npm/pip/game addons, no vendored third-party code. Python standard library for tools, with Pillow dev-only for placeholder generation.
- **Secret/artifact hygiene:** tracked/untracked non-ignored file scan found no private keys, cloud/GitHub tokens, non-empty keystore credentials, signing material, or build artifacts; `docs/export_presets.template.cfg` keeps all keystore fields empty and disables network permissions; `.gitignore` excludes real presets, keystores, `.env*`, and build outputs.
- **Outcome:** originality/licensing evidence for the current tree is complete and recorded as AC-25 `passed` (repo/license audit); the **release itself remains BLOCKED** because 462 placeholders are not final assets (AC-29) and no verified/published PC/Android artifact existed at audit time. See `docs/RELEASE_CHECKLIST.md` and `docs/KNOWN_ISSUES.md`.
- **Post-audit note (2026-12-20):** local unpublished build artifacts (Linux/Windows template + PCK; signed Android APK) were produced under gitignored `dist/` using the official Godot 4.8-stable templates and a newly generated local keystore outside git (`~/.keys/`). No asset/license status changed: 462 placeholders remain, release stays BLOCKED; details and SHA-256 values are in `docs/RELEASE_PREP_REPORT.md`.
