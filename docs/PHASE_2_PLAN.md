# Phase 2 Implementation Plan — Core Foundation

**Status:** Complete — pending user `(ok)` at the Phase 2 gate (2026-12-16). Results, evidence, limitations, and review outcome are in `docs/PHASE_2_REPORT.md`.

## Objectives

Prove Godot `4.8-stable` runs in this environment, initialize the real project, deliver the smallest playable movement/collision slice on a test map, and establish a working headless test command. No world persistence, content breadth, or UI polish is claimed in Phase 2.

## Preconditions and environment checks

1. Verify Godot `4.8-stable` runtime in this aarch64 Android userspace: try the official Linux arm64 editor/headless binary first; if it cannot run here, try a proot Ubuntu rootfs or the Android editor APK as approved fallback. Record exact artifact, source URL/hash, version output, and what worked/failed.
2. Initialize git-ignored `.godot/` cache; commit only project files.
3. Confirm image import/nearest filter and basic rendering/input work in a window/headless; record what could not be verified on this device (e.g., actual window display).

## Tasks

| ID | Task | Owner(s) | Depends on | Deliverable / acceptance |
| --- | --- | --- | --- | --- |
| P2-01 | Install and verify engine runtime | Build & Release Engineer + Technical Architect | Phase 1 `(ok)` | Engine version/path recorded in build docs; fallback tried if needed; go/no-go note if Godot cannot run here |
| P2-02 | Initialize Godot project skeleton | Technical Architect + Build & Release Engineer | P2-01 | `game/project.godot`, input map, 640×360 canvas_items/expand settings, folder skeleton matching `ARCHITECTURE.md`, placeholder art clearly labeled; no autoloads beyond agreed skeleton |
| P2-03 | Headless test runner + smoke test | QA Engineer | P2-01, P2-02 | `tests/run_tests.gd` and module test layout; exact working command documented; intentional failing assertion proves non-zero exit; simple passing smoke test runs headless |
| P2-04 | Player controller on test map | Gameplay Programmer + World Systems Programmer | P2-02, P2-03, P2-05 | InputRouter + InputIntent baseline; walk/run, jump with coyote/buffer, axis-separated tile collision, camera follow; one test map built from tiles; unit tests for movement/collision state |
| P2-05 | Tile system foundation and rendering | World Systems Programmer | P2-02 | Tile/world coordinates and chunk data baseline (`TILE=16`, `CHUNK=32`), static test chunk rendering through batched tile rendering; no per-tile nodes; collision queries |
| P2-06 | First content/resource skeleton + data validator start | Technical Architect + Inventory & Crafting Programmer | P2-02 | Minimal resource base/registry skeleton for tiles/items needed by tests; `tools/validate_content.gd` starts with schema checks on available definitions (not full 1.0 content yet) |
| P2-07 | Settings skeleton | Technical Architect + UI/UX Designer | P2-02 | `SettingsStore` loads/saves defaults in `user://settings.cfg` (window/volume/UI-scale keys only as needed); safe fallback on invalid file; test |
| P2-08 | Baseline performance measurement | QA Engineer + Technical Architect | P2-04, P2-05 | Measure test-map render/update baseline with device/build/settings recorded; note if display profiling is impossible in this environment |
| P2-09 | CI-first real check (optional if runner works) | Build & Release Engineer | P2-03 | Add only a workflow that can actually run the passing docs/content/headless tests; otherwise document local-only verification and leave CI for when executable; no fake workflow |
| P2-10 | Documentation/status/review/gate | Game Director + Senior Code Reviewer + QA Engineer | P2-01..P2-09 | README/DEVELOPMENT_STATUS/CHANGELOG/architecture notes updated accurately; independent review findings resolved; Phase 2 report asks for `(ok)` |

## Explicitly out of Phase 2

- Save system/chunk persistence, procedural world generation, biomes/structures (Phase 3).
- Inventory/crafting/combat/bosses/NPCs (Phase 4–5).
- Full UI, menus beyond debug/test hooks, localization, audio/VFX production (Phase 6).
- Android/PC export builds and device testing (Phase 8).

## Exit criteria (from ROADMAP)

- Godot `4.8-stable` verified/installed with recorded evidence (or honest blocker report if impossible here).
- Project initializes and runs a movement/collision demo on a test map.
- Headless test command runs and passes; baseline performance recorded (or environment limitation recorded).
- No save/load, progression, or content breadth claimed.

## Risks / open items

- Native Linux arm64 Godot may not run in the Android userspace; proot rootfs is not installed and Android editor APK behavior under automation is untested. This is the main Phase 2 risk; result may require ADR/fallback approval.
- GUI rendering/input may be limited on-device; headless tests can still pass, but visual verification may need user-supplied device/emulator or later environment. Report honestly rather than claiming visual verification.
- Exact `--script ../tests/run_tests.gd` invocation may need adjustment; Phase 2 documents the working form.
