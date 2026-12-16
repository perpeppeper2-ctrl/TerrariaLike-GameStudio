# Asset License Registry

**Status:** Phase 2 — one generated placeholder tileset is registered; no production assets yet. This registry must be updated before any asset is committed or shipped.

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

## Third-party code dependencies

| Dependency | Version | Purpose | License | Source | Status |
| --- | --- | --- | --- | --- | --- |
| Godot Engine | 4.8-stable (official, non-mono) | Game engine | MIT | https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_linux.arm64.zip — downloaded 2026-12-16; archive SHA-512 verified against release `SHA512-SUMS.txt`, extracted binary SHA-512 recorded (hashes and commands in `docs/PHASE_2_REPORT.md`); binary lives outside the repository | Verified headless on this device; not committed |

No npm/pip/game addon dependencies are used by the game at this time. The OpenCode agent/skill files are project instructions, not shipped game code. The Ponytail skill principle referenced by the project brief is an engineering guideline; no third-party skill files were copied into this repository.
