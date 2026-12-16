# Changelog

All notable changes to this project are documented here. Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses semantic versioning once versioned releases exist.

## [Unreleased]

### Added

- Phase 0 project bootstrap: MIT license, contributor guide, agent rules, OpenCode agent/skill/command definitions, initial design/architecture/technical/roadmap/workflow/standards documentation, issue and PR templates, and ADR-0001 (engine selection).
- Phase 1 design and architecture set (documentation only, nothing implemented):
  - Scope and design: `docs/GDD.md`, `docs/WORLD_DESIGN.md`, `docs/ACCEPTANCE_CRITERIA.md`.
  - Technical design: `docs/ARCHITECTURE.md`, `docs/DATA_SCHEMAS.md`, `docs/SAVE_FORMAT.md`, `docs/TECHNICAL_SPEC.md`.
  - Presentation/quality plans: `docs/UI_UX_SPEC.md`, `docs/ART_PRODUCTION_PLAN.md`, `docs/AUDIO_VFX_PLAN.md`, `docs/TEST_PLAN.md`.
  - Decisions: ADR-0002 (typed GDScript runtime), ADR-0003 (`.tres` content data), ADR-0004 (save format/recovery), ADR-0005 (input intent abstraction), ADR-0006 (offline single-player 1.0 scope/multiplayer deferral), ADR-0007 (engine-native headless test runner); ADR-0001 updated to accepted after Phase 0 approval.
  - Phase gate: `docs/PHASE_1_REPORT.md`, `docs/PHASE_2_PLAN.md`, status/roadmap/README updates.

### Changed

- Phase 1 finalized 1.0 scope: offline single-player (PC + Android), Survival Adventure + Creative Mode, 5 biomes, 20 regular enemies, 5 bosses, 6 NPCs, 6 material sets, 19 tools, 21 weapons (18 base + 3 boss-unique), 18 armor pieces, 7 accessories, 4 crops, 6 fish, 8 meals, 6 potions, ≥50 recipes, 20 crafted placeables, English + Thai, 4-slot local save system. Long-term vision items are explicitly deferred to the post-1.0 backlog.
- ADR-0001 engine selection marked accepted following the user's Phase 0 `(ok)`.

### Fixed

- Nothing yet; no game runtime code exists.

### Removed

- Nothing yet.

### Notes

- Phase 0 completed and approved on 2026-12-16. Phase 1 documentation completed on 2026-12-16, awaiting user `(ok)` at the Phase 1 gate.
- No Godot project, runtime code, tests, builds, production assets, or CI workflow exist yet. No playable build exists.
