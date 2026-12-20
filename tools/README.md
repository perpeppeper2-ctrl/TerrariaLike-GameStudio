# tools/ — Development Tools (Phase 9)

Engine-native GDScript tools (plus deterministic Python asset/localization generators) run through
Godot `4.8-stable`; run from the repository root.

| File | Purpose | Command |
| --- | --- | --- |
| `validate_content.gd` | Loads `res://data` through `ContentDB`, validates 1.0 content minimums and cross-references, and checks manifest/localization references (asset + localization errors must be 0) | `godot --headless --path game --script ../tools/validate_content.gd` |
| `generate_phase5_content.gd` | Deterministic Phase 5 1.0 content generator | planner/regeneration tool |
| `benchmark_baseline.gd` | Headless logic baseline: test-map world build, collision query cost, 3600-tick player motor simulation, chunk renderer setup, static memory (no display/GPU rendering) | `godot --headless --path game --script ../tools/benchmark_baseline.gd` |
| `benchmark_phase5.gd` | Headless Phase 5 CPU logic measurements | `godot --headless --path game --script ../tools/benchmark_phase5.gd` |
| `benchmark_phase6.gd` | Headless Phase 6 state timings: content/localization/manifest load, SFX pool/caption calls, presentation spawn/tick/budgets, HUD/touch layout, input mapping, settings set, UI screen refresh, static memory (no rendering/audio output) | `godot --headless --path game --script ../tools/benchmark_phase6.gd` |
| `benchmark_phase7.gd` | Headless Phase 7 B1–B6 and B8 logic/state measurements plus before/after wall→item lookup caching (no GPU/display/audio/thermal); content load handles `load_all()`'s `PackedStringArray` return | `godot --headless --path game --script ../tools/benchmark_phase7.gd` |
| `soak_phase7.gd` | Headless Phase 7 B7 60-minute fixed-tick soak (216,000 ticks, streaming, edits, liquid, dawn fan-out, combat, 12 staged save/load checkpoints, memory/orphan tracking) | `godot --headless --path game --script ../tools/soak_phase7.gd` |
| `validate_traceability.py` | Validates `docs/ACCEPTANCE_CRITERIA.md` AC-01..AC-29 rows, statuses, and doc/ADR/test/tool evidence refs | `python3 tools/validate_traceability.py` |
| `validate_release.py` | Phase 9 release audit: project/SaveSchema.GAME_VERSION/export-template version alignment, manifest provenance/counts, font SHA-256, release docs/draft markers, secret-free export template, tracked+untracked non-ignored secrets/artifacts/caches, dependency whitelist; exit 0 = metadata consistent but always prints `release_status: BLOCKED` pending blockers/manual sign-off and user approval; exits 1 on audit errors | `python3 tools/validate_release.py` |
| `gen_class_cache.py` | Regenerates `game/.godot/global_script_class_cache.cfg` (70 classes) before any headless engine run so class-typed autoloads parse on a fresh checkout | `python3 tools/gen_class_cache.py` |
| `pack_pck.gd` | Headless PCK builder (no editor): saves `project.binary`, regenerates the class cache, packs `game/` into `dist/pck/TerrariaLikeGameStudio.pck` (override with `PCK_OUT`); run `gen_class_cache.py` first on a fresh checkout | `godot --headless --path game --script ../tools/pack_pck.gd` |
| `build_android_apk.py` | Pure-Python Android packer: patches `AndroidManifest.xml`/`resources.arsc` in the official release template, keeps arm64-v8a, adds `assets/assets.sparsepck` + `assets/_cl_`, aligns and signs with `apksigner` using env-var keystore only | `python3 tools/build_android_apk.py --pck dist/pck/TerrariaLikeGameStudio.pck --out dist/android/...apk` |
| `export_pc.sh` | Reproducible Linux/Windows x86_64 export: builds the PCK and copies the official template + adjacent PCK (no editor); exits `BLOCKED` when templates/presets are missing | `tools/export_pc.sh [linux\|windows]` |
| `export_android.sh` | Reproducible Android `arm64-v8a` APK build using env-var signing only (PCK via `pack_pck.gd` + `build_android_apk.py`); `aab` exits `BLOCKED` (needs editor Gradle exporter) | `tools/export_android.sh [apk\|aab]` |
| `generate_phase6_assets.py` | Deterministically generates original placeholder pixel art/9-slice/parallax/sprites/VFX and synthesized WAV SFX/music/ambience, writes `game/assets/art_manifest.json`, and patches `icon_ref` on item/status `.tres` files | `python3 tools/generate_phase6_assets.py` |
| `generate_phase6_localization.py` | Deterministically generates EN/TH catalogs `game/assets/localization/strings.{en,th}.json` | `python3 tools/generate_phase6_localization.py` |

On this Android device prefix Godot commands with the glibc-loader invocation from
`docs/PHASE_2_REPORT.md`. `tools/validate_content.gd` covers the full 1.0 dataset and Phase 6 manifest/localization
checks; `tools/benchmark_phase7.gd` and `tools/soak_phase7.gd` were rerun on the Phase 9 tree
(benchmark exit 0; soak `b7_result: PASS`). `tools/validate_release.py` reports `release_status: BLOCKED`
(462 placeholders; manual device/display/audio/Thai sign-off) with `errors=0`. Local unpublished artifacts were built under gitignored `dist/` (see `docs/RELEASE_PREP_REPORT.md`); the Android APK is not installed/tested. No CI workflow uses these tools yet (local-only verification).
