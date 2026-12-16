# Asset License Registry

**Status:** Phase 1 complete — no production, placeholder, or third-party assets/dependencies have been added yet. This registry must be updated before any asset is committed or shipped.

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
| _none yet_ | — | — | — | — | — |

## Third-party code dependencies

| Dependency | Version | Purpose | License | Source | Status |
| --- | --- | --- | --- | --- | --- |
| Godot Engine | 4.8-stable (planned) | Game engine | MIT | https://godotengine.org (verified release tag/repo; artifact not downloaded/installed yet) | Planned, not installed; installation/verification in Phase 2 |

No npm/pip/game addon dependencies are used by the game at this time. The OpenCode agent/skill files are project instructions, not shipped game code. The Ponytail skill principle referenced by the project brief is an engineering guideline; no third-party skill files were copied into this repository.
