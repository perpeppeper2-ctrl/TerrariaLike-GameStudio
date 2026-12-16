# Coding Standards

**Status:** Applies to all future code; no runtime code exists yet.

## 1. General engineering

- Follow Ponytail lean principles: reuse engine/library/existing code first; add the smallest complete change; do not add abstractions, options, or dependencies nobody asked for.
- Keep modules consistent with `docs/ARCHITECTURE.md`; never put gameplay logic in one giant script.
- Preserve validation, error handling, security, accessibility, and data-loss protection when simplifying.
- Do not implement unrelated features in the same change.
- Prefer plain, readable code over cleverness. Comment only the *why* the code cannot show; use `shortcut: <limit>, <when to upgrade>` for known shortcuts.

## 2. GDScript / Godot conventions

- Target Godot 4.8-stable; use typed GDScript wherever practical (`var count: int`, typed function args/returns, `class_name` for module-level types where appropriate).
- Formatting: tabs for indentation, 4-column tab width, UTF-8, LF line endings, final newline; 100–120 character soft line limit.
- Naming: `snake_case` files and functions/variables, `PascalCase` classes/nodes/types, `UPPER_SNAKE_CASE` constants, signals in past tense (`tile_changed`, `item_crafted`).
- Node names in scenes: PascalCase; keep scene trees shallow and avoid fragile absolute node paths. Use exported references, typed interfaces, groups sparingly, or signals.
- Prefer composition and small behavior units over deep inheritance. Avoid per-frame work when an event/timer/tick interval is enough.
- Autoloads only for app-level services; no domain rules hidden in singletons.
- Avoid `get_node("/root/...")` coupling across modules; coordinate through module APIs/events.
- Clean up connections and pooled objects; guard against freed-instance access (`is_instance_valid`).
- No hard-coded user-facing strings in UI; use translation keys.
- No secrets, tokens, signing passwords, or personal paths in code, configs, or logs.

## 3. Content and data

- Content definitions have stable string IDs; never rely on array positions in saves.
- Validate IDs, ranges, and references at load/CI time; fail clearly with actionable messages.
- Separate immutable definitions from runtime state.
- World generation must be deterministic from seed + generator version; record generator version changes.
- Tuning numbers live in data resources, not scattered magic constants, unless trivially local.

## 4. Save data and error handling

- All save writes are atomic with temp file, validation/checksum, backup retention, and schema version.
- Load/migration errors produce user-safe failure messages and preserve the original file; never silently overwrite a good save.
- Validate external/file input at boundaries (save files, world templates, mod/blueprint data, network messages).
- Fail safely on unknown newer save versions.

## 5. Testing

- Put tests under `tests/` mirroring modules; use deterministic seeds/fixtures.
- Every non-trivial branch, parser/validator, save/migration path, inventory/crafting/damage rule, and streaming boundary needs a small automated test or assert-based self-check.
- Bug fixes add regression tests where practical.
- Tests must be runnable headlessly (Godot headless or equivalent) once the project exists.
- Do not weaken assertions or skip tests to make a build pass without documenting why and getting approval.

## 6. Performance rules

- No per-frame allocations or node creation/destruction in hot loops; use pooling for projectiles, particles, damage numbers, pickups.
- Cull off-screen rendering; simulate far/idle entities at intervals or not at all.
- Batch tile rendering per chunk; use texture atlases; avoid per-tile nodes.
- Bound pathfinding/spawn/AI budgets; spread heavy work across ticks where possible.
- Any new system must be checked for performance impact (Phase 7 profiling gates; lightweight checks earlier).
- Do not "optimize" by degrading gameplay fairness or removing accessibility/validation.

## 7. Asset standards

- Pixel art only from original/licensed sources; record every asset in `docs/ASSET_LICENSES.md`.
- Use the naming/layout rules in `docs/ART_BIBLE.md`; sprites use transparent PNG, consistent frame size/pivot.
- Do not commit large generated/exported binaries or source archives unless required; use Git LFS only when justified.
- Placeholder assets must be clearly named/tracked as placeholders and replaced before release.

## 8. Git conventions

- Branch: `feat/...`, `fix/...`, `docs/...`, `chore/...`; commit messages follow Conventional Commits (`feat(player): ...`, `fix(save): ...`).
- Keep diffs focused; do not mix formatting-only rewrites with behavior changes.
- Never commit `.godot/`, build outputs, APK/AAB/PCK files, keystores, `export_presets.cfg` with secrets, `.env`, or logs.
- Never force-push `main` without explicit approval.

## 9. Documentation

- Update docs and `CHANGELOG.md` in the same change as behavior/architecture changes.
- Mark planned vs implemented clearly; implemented claims must point to real files and executed tests.
- Record significant decisions as ADRs under `docs/decisions/`.
