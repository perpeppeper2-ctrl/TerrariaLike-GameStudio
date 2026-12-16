# tools/ — Development Tools (Phase 3)

Small engine-native GDScript tools run through Godot `4.8-stable`; run from the repository root.

| File | Purpose | Command |
| --- | --- | --- |
| `validate_content.gd` | Loads `res://data` through `ContentDB`, validates the Phase 3 TileDef/ItemDef subset, fails non-zero on errors, and prints that the 1.0 content minimum is not yet met | `godot --headless --path game --script ../tools/validate_content.gd` |
| `benchmark_baseline.gd` | Headless logic baseline: test-map world build, collision query cost, 3600-tick player motor simulation, chunk renderer setup, static memory (no display/GPU rendering) | `godot --headless --path game --script ../tools/benchmark_baseline.gd` |

On this Android device prefix with the glibc-loader invocation from `docs/PHASE_2_REPORT.md`.
The validator intentionally stays partial in Phases 2–3: full 1.0 content counts/references are a
Phase 5/7 gate. No CI workflow uses these tools yet (local-only verification in Phases 2–3).
