# Known Issues — Pre-1.0

**Last updated:** 2026-12-20 (release preparation follow-up)
**Release status:** BLOCKED — see `docs/RELEASE_CHECKLIST.md` and `docs/RELEASE_PREP_REPORT.md`.

Severity: **Blocker** (cannot release), **Major** (release risk or missing core scope), **Minor** (quality/performance), **Nit** (wording/edge case). Status: Open / Documented / Deferred.

## Release blockers

| ID | Severity | Area | Issue | Evidence | Status |
| --- | --- | --- | --- | --- | --- |
| KI-01 | Blocker | Assets | 462 of 464 manifest entries are `status: "placeholder"` (icons, panels, tilesets, parallax, sprites, VFX, SFX, music, ambience). They are original MIT work, but not final art/audio. | `game/assets/art_manifest.json`, `docs/ASSET_LICENSES.md`, AC-29 | Open |
| KI-02 | Blocker | Platform | PC artifacts now exist locally (gitignored `dist/linux`, `dist/windows`: official 4.8-stable templates + adjacent PCK). Linux x86_64 boots headless under QEMU/proot with 0 `SCRIPT ERROR`. Windows `.exe` is not executed here, and the Godot editor still crashes on this host (build pipeline avoids it). AAB is not built. | `docs/RELEASE_PREP_REPORT.md` §2, `tools/export_pc.sh`, `tools/pack_pck.gd` | Open (partially cleared) |
| KI-03 | Blocker | Platform | Signed Android arm64-v8a APK was built locally (`dist/android`, v2+v3 signature verified) but **not installed or launched**: Android Automation accessibility service is not running, Shizuku has no AntiGem permission, and no ADB device is attached. App ID is still placeholder `com.example.terrarialikegamestudio`; launcher icon is the Godot template default; no custom icon; regular PCK at `assets/assets.sparsepck` is unproven on device; AAB unavailable. | `docs/RELEASE_PREP_REPORT.md` §2–3 | Open |
| KI-04 | Blocker | Verification | No real display/GPU rendering, physical touch/mouse/controller, audio output, Android lifecycle/thermal/battery, or Thai typography verification. All evidence is headless (plus the QEMU Linux boot smoke). | `docs/PHASE_8_REPORT.md`, `docs/RELEASE_PREP_REPORT.md` §2–3, AC-18/19/20/22/24 | Open |
| KI-05 | Major | Gameplay | Live `WorldRuntime` does not yet wire combat/enemies/bosses, NPC schedules/housing in-world, crops/fishing, chest seeding, or the creative item palette. | `README.md` status, `docs/PHASE_8_REPORT.md` §7 | Open |
| KI-06 | Major | Localization | Thai translations are project-drafted and have not had native-speaker review; rendered glyph shaping/layout expansion is unverified. | `docs/ASSET_LICENSES.md`, AC-20 | Open |
| KI-07 | Minor | Process | No CI workflow runs the suite; verification is local-only. | `.github/workflows/README.md`, `tools/README.md` | Documented |

## Release preparation follow-up issues

| ID | Severity | Area | Issue | Status |
| --- | --- | --- | --- | --- |
| KI-15 | Major | Android packaging | Release keystore is a newly generated local key (`~/.keys/terrarialike-release.p12`, outside git); the project owner must back it up or replace it with the production signing key before distribution. | Open |
| KI-16 | Minor | Build pipeline | `tools/gen_class_cache.py` regenerates `game/.godot/global_script_class_cache.cfg` before headless runs and `tools/pack_pck.gd` regenerates it again at pack time because Godot editor import crashes on this host; clean desktop `--import` remains unverified here. | Open |
| KI-17 | Minor | Build pipeline | The non-gradle Android template keeps its own `minSdkVersion=24`; the preset's Gradle `min_sdk="26"` is not applied by the manual packer. | Open |
| KI-18 | Nit | Build pipeline | `tools/export_android.sh aab` exits `BLOCKED` (AAB needs the Godot editor Gradle exporter). | Open |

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

- Godot `4.8-stable` editor mode crashes on this Android host (both the arm64 binary through the glibc loader and the x86_64 binary under QEMU). Headless script mode and the release templates work. The build pipeline (`tools/pack_pck.gd`, `tools/export_pc.sh`, `tools/export_android.sh`) avoids the editor; a normal desktop `--import` path remains unverified here.
- Full official `4.8-stable` export templates are installed at `~/.local/share/godot/export_templates/4.8.stable/` (verified 2026-12-20), and the Android SDK is at `~/android-sdk`; its x86_64 build-tools binaries cannot run on this arm64 host, but the pipeline uses Termux arm64 `aapt2`/`apksigner`/Java and a Python packer instead.
- The release keystore lives outside the repo at `~/.keys/terrarialike-release.p12` with its password at `~/.keys/terrarialike-release.pass` (both mode `600`, gitignored by pattern and outside the tree). Never commit them.
- Real device testing is blocked until the Android Automation accessibility service is re-enabled by the user (toggle off/on in Android Settings → Accessibility) or Shizuku/ADB access is granted.
- Benchmark/soak numbers are headless logic timings on this Android userspace (aarch64, 8 cores, ~11 GiB RAM); they are not GPU/FPS/thermal measurements.
- The Godot binary lives outside the repository and is not shipped.
