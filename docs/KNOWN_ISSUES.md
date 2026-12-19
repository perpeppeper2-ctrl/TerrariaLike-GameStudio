# Known Issues — Pre-1.0

**Last updated:** 2026-12-19 (Phase 9 release audit)
**Release status:** BLOCKED — see `docs/RELEASE_CHECKLIST.md`.

Severity: **Blocker** (cannot release), **Major** (release risk or missing core scope), **Minor** (quality/performance), **Nit** (wording/edge case). Status: Open / Documented / Deferred.

## Release blockers

| ID | Severity | Area | Issue | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| KI-01 | Blocker | Assets | 462 of 464 manifest entries are `status: "placeholder"` (icons, panels, tilesets, parallax, sprites, VFX, SFX, music, ambience). They are original MIT work, but not final art/audio. | `game/assets/art_manifest.json`, `docs/ASSET_LICENSES.md`, AC-29 | Open |
| KI-02 | Blocker | Platform | No PC (`.exe`/`.x86_64`) export was built: Godot `4.8-stable` export templates are not installed. | `docs/PHASE_8_REPORT.md` §3, `tools/export_pc.sh` exits `BLOCKED` | Open |
| KI-03 | Blocker | Platform | No Android APK/AAB was built or installed: export templates, Android SDK, and signing keystore are unavailable. | `docs/PHASE_8_REPORT.md` §3, `tools/export_android.sh` exits `BLOCKED` | Open |
| KI-04 | Blocker | Verification | No real display/GPU rendering, physical touch/mouse/controller, audio output, Android lifecycle/thermal/battery, or Thai typography verification. All evidence is headless. | `docs/PHASE_8_REPORT.md`, AC-18/19/20/22/24 | Open |
| KI-05 | Major | Gameplay | Live `WorldRuntime` does not yet wire combat/enemies/bosses, NPC schedules/housing in-world, crops/fishing, chest seeding, or the creative item palette. | `README.md` status, `docs/PHASE_8_REPORT.md` §7 | Open |
| KI-06 | Major | Localization | Thai translations are project-drafted and have not had native-speaker review; rendered glyph shaping/layout expansion is unverified. | `docs/ASSET_LICENSES.md`, AC-20 | Open |
| KI-07 | Minor | Process | No CI workflow runs the suite; verification is local-only. | `.github/workflows/README.md`, `tools/README.md` | Documented |

## Technical risks (from independent review, non-blocking)

| ID | Severity | Area | Issue | Status |
| --- | --- | --- | --- | --- |
| KI-08 | Minor | Save | `GameSession.notify_saved()` runs on a queued save (`SaveResult.queued == true`) before the commit happens. No data loss today because persisted chunks are re-collected, but the guard should be `if result.ok and not result.queued`. | Documented (`game/ui/game_session.gd`) |
| KI-09 | Nit | World | On a new world, `session.player_tile` is the floor tile under the feet; on load it is the body tile. It self-corrects on the first `step()` and nothing y-sensitive reads it in between. | Documented (`game/world/world_runtime.gd`) |
| KI-10 | Nit | Lifecycle | `world_runtime.has_method(...)` is called without `is_instance_valid()`. Unreachable through `TestMap` (the runtime is never freed externally), but an externally freed runtime would throw. | Documented (`game/ui/game_session.gd`) |
| KI-11 | Minor | Performance | Chunk streaming is budgeted at 2 whole chunks per frame (~7.3 ms each from B2), and `start_world` preloads 49 chunks synchronously. Crossing a chunk border can cost ~15 ms in one frame. | Open (`game/world/world_runtime.gd`) |
| KI-12 | Minor | Performance | Every successful edit triggers `GameSession.state_changed` → full `GameUI.refresh()`, rebuilding the HUD/touch overlay. Holding touch at 4.5 Hz rebuilds the UI ~4.5×/s. | Open (`game/ui/game_session.gd` → `game/ui/game_ui.gd`) |
| KI-13 | Nit | Input | Dragging a world finger over a HUD control keeps aiming; only the press is `TouchLayout`-filtered. Release over HUD clears aim correctly. | Documented (`game/world/test_map.gd`) |
| KI-14 | Minor | Test coverage | No direct assertions for `simulation_paused()`'s `_background_paused` branch, `PlayerController` pause early-return, real-mouse aiming in `TestMap`, or world-finger release over a HUD rect. | Open |

## Documented environment limitations

- The headless suite requires the Android-device glibc-loader invocation and the git-ignored `game/.godot/global_script_class_cache.cfg` workaround (editor import crashes on this device). A normal desktop checkout is expected to generate it with `godot --headless --path game --import`, but that path is unverified here.
- Benchmark/soak numbers are headless logic timings on this Android userspace (aarch64, 8 cores, ~11 GiB RAM); they are not GPU/FPS/thermal measurements.
- The Godot binary lives outside the repository and is not shipped.
