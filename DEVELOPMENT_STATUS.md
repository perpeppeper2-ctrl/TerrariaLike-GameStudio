# Development Status

**Last updated:** 2026-12-16
**Current phase:** Phase 2 — Core Foundation: **COMPLETE — awaiting user `(ok)` at the Phase 2 gate**
**Next phase:** Phase 3 — World Systems: **NOT STARTED** (blocked by the Phase 2 gate)
**Build status:** Godot `4.8-stable` project boots headless on this device with a movement/collision test map and placeholder tileset. 34 headless unit tests (468 assertions) pass. No exported/playable release build, no display-verified gameplay, no save/load, no world generation, and no 1.0 content.

## Phase tracker

| Phase | Status | Notes |
| --- | --- | --- |
| 0 — Project Initialization | Complete — approved by user `(ok)` | Repository, docs, agents, skills, commands, ADR-0001 accepted |
| 1 — Game Design & Architecture | Complete — approved by user `(ok)` (2026-12-16) | GDD, world design, architecture, schemas, UI/art/audio/test plans, acceptance criteria, ADR-0002–0007 accepted; review evidence in `docs/PHASE_1_REPORT.md` |
| 2 — Core Foundation | Complete — awaiting user `(ok)` at gate | Godot 4.8 verified headless; project skeleton, movement/collision test slice, chunk foundation, content/settings skeleton, runner, validator, baseline; independent review findings resolved (re-review APPROVE); evidence in `docs/PHASE_2_REPORT.md`; no save/load or 1.0 content |
| 3 — World Systems | Not started | Requires Phase 2 `(ok)`; save/load, chunk streaming, deterministic generation, mining/placing |
| 4 — Gameplay Systems | Not started | — |
| 5 — World Content | Not started | — |
| 6 — UI and Presentation | Not started | — |
| 7 — Quality Assurance | Not started | — |
| 8 — Platform Support | Not started | — |
| 9 — Release Preparation | Not started | — |

## What exists now (verified)

- Local independent Git repository at `/data/user/0/ai.antigem/files/home/projects/TerrariaLike-GameStudio`; public GitHub repository `https://github.com/perpeppeper2-ctrl/TerrariaLike-GameStudio` (MIT, `main`).
- Phase 0/1 design, architecture, schema, plan, and ADR documents (ADR-0001–0007 accepted). Design content remains **planned, not implemented** unless stated below.
- **Godot `4.8-stable` runtime (outside repo):** official Linux arm64 non-mono release archive `Godot_v4.8-stable_linux.arm64.zip` downloaded from the official release, archive SHA-512 verified against `SHA512-SUMS.txt`, extracted to `~/tools/godot/Godot_v4.8-stable_linux.arm64` (binary SHA-512 recorded in report); runs headless on this device through the glibc loader (`ld-linux-aarch64.so.1`), version `4.8.stable.official.6b1d9928d`. Direct execution fails on Android bionic; editor import and GUI rendering are not verified (editor/import crashes in this environment, including a proot Ubuntu 24.04 import attempt). Exact commands/hashes in `docs/PHASE_2_REPORT.md`.
- **Godot project (`game/`):**
  - `project.godot`: main scene `res://world/test_map.tscn`, 640×360 viewport, `canvas_items`/`expand`, nearest texture filter, 60 Hz physics, input map for default keyboard/mouse actions.
  - Autoloads registered: `SettingsStore`, `ContentDB`, `GameEvents` only (Phase 2 deviation; `SaveService`/`App` are Phase 3+).
  - Player: `InputIntent`, `InputRouter` (keyboard/mouse defaults → intent; no controller/touch/aim/rebinding yet), `MovementConfig` + `movement_config.tres` (move speed 110 px/s, gravity 950, jump velocity 315 ≈ 3-tile apex, variable jump cut, coyote 0.1 s, jump buffer 0.1 s), `PlayerMotor` (axis-separated tile collision), `PlayerController`, `CameraFollow`.
  - World/chunks: `ChunkData` (32×32 tile/wall/liquid arrays + dirty flag), `ChunkRenderer` (one Node2D per chunk, batched `_draw()`, no per-tile nodes), `WorldState`/`EditResult` (chunk ownership, load/bounds/is_solid queries, rect collision, tile/wall/liquid edits with dirty tracking; only `set_tile` emits `world_tile_changed` in Phase 2 (`GameEvents.world_tile_changed` is declared for the Phase 3 bridge)), `test_map.tscn` test map.
  - Content: partial `TileDef`/`ItemDef` resources with invalid sentinel defaults so omitted required fields fail, `ContentDB` loading/validating 4 tile `.tres` and 2 item `.tres` files with partial schema checks (missing boolean `solid` key still defaults true; documented limit); `PLACEHOLDER_tileset.png` (80×16) and placeholder notice.
  - Settings: `SettingsStore` defaults/validation/load/save with safe fallback for `user://settings.cfg` (video/audio/UI-scale keys), non-finite float rejection, atomic temp/`.bak` swap with backup recovery; not yet applied to engine window/audio at runtime.
- **Tests:** engine-native headless runner `tests/run_tests.gd`; 7 unit test files (chunk data, world state, input router, player motor, content DB, settings, project config/renderer/camera); duplicate/invalid/missing-required-field fixtures; intentional-failing selfcheck in `tests/selfcheck/`. **34 tests / 468 assertions pass**; selfcheck exits non-zero. Main-scene boot smoke passes 120, 600, and 3600 fixed frames headless with exit 0.
- **Tools:** `tools/validate_content.gd` (passes on Phase 2 data, reports 1.0 content minimum not yet met) and `tools/benchmark_baseline.gd` (headless logic baseline recorded in `docs/PHASE_2_REPORT.md`).
- **Docs/status updated:** `README.md`, `AGENTS.md`, `CHANGELOG.md`, `DEVELOPMENT_STATUS.md`, `docs/ARCHITECTURE.md`, `docs/DATA_SCHEMAS.md`, `docs/TEST_PLAN.md`, `docs/CODING_STANDARDS.md`, `docs/ROADMAP.md`, `docs/ASSET_LICENSES.md`, `docs/PHASE_2_PLAN.md`, `docs/PHASE_2_REPORT.md`, `game/README.md`, `tests/README.md`, `tools/README.md`.

## What does not exist yet

- No `SaveService`/`App` autoloads, save/load, backups, migrations, or chunk persistence.
- No procedural world generation, biomes, cave/structure generation, chunk streaming, or day/night/weather.
- No mining/placing/interaction, inventory/hotbar, crafting, chests, equipment, combat, enemies, bosses, NPCs, quests, farming/fishing/cooking/alchemy.
- No UI screens/HUD/menus, touch/controller input mapping, aim pointer, rebinding, localization (English/Thai), audio, or VFX.
- No one-way platforms/drop-through, liquid swimming, dash, or run-speed differentiation (single horizontal speed).
- No full 1.0 content counts; TileDef/ItemDef implement only partial field subsets.
- No exported PC/Android build, install, or device test; no display/GPU rendering verification; no production assets (placeholder art only).
- No active CI workflow; Phase 2 verification was local-only (P2-09 deferred, no fake workflow).
- The 136-boss roster, multiplayer, automation, vehicles, space, and other long-term features remain post-1.0 backlog only.

## Verified environment (2026-12-16)

- Host: Android 16 userspace, aarch64 (arm64-v8a), Linux kernel 6.1, 8 CPU cores, ~11 GiB RAM.
- Tools: Git 2.56.1, GitHub CLI 2.106.1, OpenCode 2.5.1, Node 26.14.0, npm 12.2.3, pnpm 12.29.0, Python 3.14.10, OpenJDK 21, `proot-distro` (Ubuntu 24.04 container present; used for one failed import attempt; `libfontconfig1` installed inside it).
- Engine: Godot `4.8-stable` Linux arm64 release archive downloaded from the official release, archive SHA-512 matched `SHA512-SUMS.txt` (extracted binary hash recorded in the report as provenance only); runs headless through glibc loader. See `docs/PHASE_2_REPORT.md` §2.
- Apple/Windows/macOS engines, Android export SDK/templates, PC export templates: not installed/verified.

## Verification status

- Automated tests: **34 passed, 0 failed** (`tests/run_tests.gd`, 468 assertions, 7 files); intentional failing selfcheck exits 1.
- Content validation: `tools/validate_content.gd` passes on Phase 2 subset (tiles=4, items=2, errors=0); 1.0 content minimum **not yet met** by design.
- Boot smoke: headless main scene, 120 frames and 600 frames, exit 0 (fixed-fps; not a performance or display test).
- Baseline: headless logic timings recorded in `docs/PHASE_2_REPORT.md` §4.4; **not** rendering/GPU/FPS measurements.
- Independent review: see `docs/PHASE_2_REPORT.md` §6.
- Device/display/export tests: not run (no display/GUI verification possible here; no exports built).

## Blockers / risks

1. **Phase gate:** Phase 3 cannot begin until the user replies `(ok)` after reviewing the Phase 2 report.
2. **Editor import/GUI unverified on this device:** Godot editor/import crashes with allocator errors (`free(): invalid size` / `double free or corruption`) in this Android/proot environment; headless game/tests work via glibc loader. A local handwritten `.godot/global_script_class_cache.cfg` is required here for `class_name` resolution; import of the PNG as a Godot resource is not exercised (runtime raw-image fallback is used). A normal PC checkout is expected to generate the cache via `--import`/editor, but that could not be verified here.
3. **Display/rendering/input not verified:** headless boot does not prove visuals, nearest-filter appearance, actual input mapping in a window, camera smoothness, or frame pacing. On-device display/keyboard/controller/touch verification is still pending.
4. **Android/PC export toolchain unverified:** export templates, Android SDK/JDK/signing are not set up; no APK/PC build exists.
5. **Content scope:** 1.0 minimums are large (20 enemies, 5 bosses, 6 NPCs, ≥50 recipes, full art/audio/localization); TileDef/ItemDef are partial subsets and full content validation remains Phase 4–5/7 work.
6. **Performance targets:** budgets remain unmeasured goals; baseline here is logic-only headless timing on a phone userspace, not display FPS or desktop/Android target hardware.
7. **Pre-release saves:** save compatibility does not exist yet; migration fixtures start in Phase 3.

## Next step

On user `(ok)` at the Phase 2 gate: begin Phase 3 (World Systems) per `docs/ROADMAP.md` — chunk streaming, deterministic generation, mining/placing interaction, save/load with backups/recovery — then stop for the next `(ok)`.
