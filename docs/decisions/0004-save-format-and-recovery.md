# ADR-0004: Save Format and Recovery — JSON Metadata + Binary zstd Dirty Chunks

- **Status:** Accepted — approved by user `(ok)` at the Phase 1 gate (2026-12-16)
- **Date:** 2026-12-16
- **Decision owner:** Technical Architect
- **Related:** `docs/SAVE_FORMAT.md`, `docs/TECHNICAL_SPEC.md`, `docs/ARCHITECTURE.md`

## Context

Players must never lose worlds to crashes, corruption, or interrupted saves, and only edited chunks should be stored (unmodified chunks regenerate deterministically). The format must be inspectable/debuggable, versioned, migratable, bounded against malformed input, and safe on Android backgrounding. Options: one binary blob; JSON-only everything; JSON manifest/state plus compact binary dirty chunks; SQLite/local DB.

## Options considered

### JSON manifest/state + zstd binary dirty chunks (chosen)

- JSON keeps manifest and player/world state readable, versionable, and easy to validate/migrate with bounded parsing.
- Chunk arrays (1024 tiles/walls/liquids) compress extremely well as compact binary (palette + raw arrays + zstd), keeping saves small and fast.
- Per-file SHA-256 checksums and sizes in the manifest allow independent validation and recovery of `main`/`backup_1`/`backup_2`.
- Staging directory + filesystem rename rotation gives atomic commit semantics without a database engine.
- Explicit bounded parsing avoids Godot object deserialization (`bytes_to_var*`) security/robustness issues.

### Single binary blob

- Compact but opaque; partial corruption can lose the entire save; harder migrations and debugging; no per-chunk integrity boundary.

### JSON-only everything

- Human-readable but large/slow for dense chunk arrays (1024 cells × layers × many dirty chunks); more parse time/memory on mobile; still needs validation.

### SQLite / embedded DB

- Transactions/indexing are nice, but adds a native dependency/extension not in the standard Godot build, platform/export complexity, and more attack surface than needed for 4 local slots.

## Decision

Use a save slot directory containing `main/` with `manifest.json`, `state.json`, and `chunks/c_<cx>_<cy>.bin` (palette-delta-free full chunk arrays compressed with zstd, SHA-256 in manifest/payload header), plus `backup_1/`, `backup_2/`, and `staging/`. Writes stage all files, validate them by decoding, then rotate `main → backup_1 → backup_2` and `staging → main` via same-filesystem renames. Loads validate before applying any state; recovery offers valid backups; migrations operate on validated copies; newer versions are refused. No Godot object deserialization on save data. Details and exact fields are in `docs/SAVE_FORMAT.md`.

## Consequences

- Positive: strong data-loss protection (2 backups, atomic staging), dirty-only compact storage, deterministic regeneration, testable corruption/migration scenarios, no new dependencies.
- Negative: custom codec/migration/rotation code must be rigorously tested (Phase 3/7); zstd APIs in Godot 4.8 must be verified on target platforms in Phase 2 (fallback compression scheme would require ADR revision); directory rename semantics on Android must be verified in Phase 8.
- Save compatibility: `save_version` and `generator_version` are independent; migrations required for format/worldgen changes; pre-1.0 saves are not guaranteed compatible until release policy is finalized.

## Revisit triggers

- Godot 4.8 zstd or directory rename behavior fails on a target platform.
- Measured save/load times or save sizes exceed budgets after optimization.
- Post-1.0 cloud/online saves require a different sync model (new ADR required).
