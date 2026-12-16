# ADR-0003: Content Data Format — Typed Godot `.tres` Resources with Stable IDs

- **Status:** Accepted — approved by user `(ok)` at the Phase 1 gate (2026-12-16)
- **Date:** 2026-12-16
- **Decision owner:** Technical Architect
- **Related:** `docs/DATA_SCHEMAS.md`, `docs/ARCHITECTURE.md`, `docs/TECHNICAL_SPEC.md`, `docs/CODING_STANDARDS.md`

## Context

The game needs many data definitions (tiles, items, recipes, skills, statuses, biomes, weather, enemies, bosses, loot, NPCs, quests, crops, fish tables) with validated fields, references between definitions, localization keys, and stable IDs that saves can reference. Options: typed Godot `Resource` files (`.tres`) loaded by an in-game registry; plain JSON/CSV; a database/spreadsheet export; hard-coded GDScript constants/tables.

## Options considered

### Typed `Resource` definitions (`.tres`) + `ContentDB` (chosen)

- Native Godot resources: typed classes (`class_name TileDef`, etc.), inspector-editable, fast loading, resource references can be validated by type + stable ID.
- Works directly with headless GDScript tooling/tests and export packaging under `res://`.
- Supports sub-resources (AttackDef, TradeEntry, phases) with explicit schemas.
- Stable namespaced string IDs remain the save/reference key; file path follows ID naming.

### JSON/CSV files + custom loader

- Tool-agnostic and easy to bulk-edit/generate; but requires hand-written parsing/typing/defaults/error handling and duplicates Godot's resource system.
- References become loose strings everywhere; less engine-native editor support.

### Hard-coded GDScript tables

- Fast to start for a prototype but poor for large content growth, localization tooling, validation, and non-programmer editing; compile-time coupling to every content addition.

## Decision

Maintain content as **typed Godot `Resource` `.tres` files** under `game/data/<domain>/`, indexed by namespace-style stable IDs (`tile.*`, `item.*`, etc.), loaded and validated at boot/CI by `ContentDB` and `tools/validate_content.gd`. Immutable definitions are separate from runtime state. Localization keys resolve to `en`/`th` string tables. Generated bulk content may be produced by tools, but `.tres` remains the canonical runtime format.

## Consequences

- Positive: native type safety/tooling, one loader/validator, strong reference checks, seamless test/export behavior, stable IDs for saves.
- Negative: `.tres` text diffs can be noisy; graph of references requires careful validation; editing bulk recipes/items by hand is slower than spreadsheets, so small generator/lint tools may be needed in Phases 4–5.
- Mitigations: `validate_content.gd` in CI, consistent file naming, generator utilities only when a real bulk-authoring need appears.

## Revisit triggers

- Content authoring volume makes `.tres` maintenance error-prone even with generation tooling.
- A platform/build restriction prevents loading `.tres` as planned.
