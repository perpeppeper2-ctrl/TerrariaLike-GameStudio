# Development Status

**Last updated:** 2026-12-18
**Current phase:** Phase 6 — UI and Presentation: **COMPLETE — pending user gate review (2026-12-18)**
**Next phase:** Phase 7 — Quality Assurance: **NOT STARTED** (requires user `(ok)` at the Phase 6 gate)
**Build status:** Godot `4.8-stable` project boots headless on this device with the Phase 2–5 world/gameplay/content systems and the Phase 6 headless UI/session/settings/localization/input/audio-presentation layer over placeholder assets. **126 headless tests (548,206 assertions, 26 files) pass**; `tools/validate_content.gd` passes with `errors=0 min_errors=0 asset_loc_errors=0` and `1.0 content minimums: PASSED`; boot smoke (`--quit-after 600`) exits 0. **No display/GPU rendering, physical input hardware, audio output/loudness, Thai typography, live `WorldRuntime` gameplay integration, or PC/Android export has been verified.**

## Phase tracker

| Phase | Status | Notes |
| --- | --- | --- |
| 0 — Project Initialization | Complete — approved by user `(ok)` | Repository, docs, agents, skills, commands, ADR-0001 accepted |
| 1 — Game Design & Architecture | Complete — approved by user `(ok)` (2026-12-16) | GDD, world design, architecture, schemas, UI/art/audio/test plans, acceptance criteria, ADR-0002–0007 accepted; review evidence in `docs/PHASE_1_REPORT.md` |
| 2 — Core Foundation | Complete — continued into Phase 3 | Godot 4.8 verified headless; project skeleton, movement/collision test slice, chunk foundation, content/settings skeleton, runner, validator, baseline; independent review APPROVE; evidence in `docs/PHASE_2_REPORT.md` |
| 3 — World Systems | Complete — approved by user `(ok)` (2026-12-17) | Deterministic terrain generation (`TerrainGenerator`, `StableHash`), `ChunkStreamer` (load 3 / unload 5), `InteractionService` (tool/tier gating, mining/placing/drops), `SaveService`/`SaveRepository`/`SaveSchema`/`ChunkCodec` (4 slots, zstd chunks, atomic rotation, 2 backups, recovery, v0→v1 migration); independent review APPROVE (static); evidence in `docs/PHASE_3_REPORT.md` |
| 4 — Gameplay Systems | Complete — approved by user `(ok)` (2026-12-17) | Inventory/hotbar/equipment/chests, crafting/station proximity, combat/statuses/hazards, enemies/loot, progression/skills/respec, extended `ContentDB` validation; evidence in `docs/PHASE_4_REPORT.md` |
| 5 — World Content | Complete — approved by user `(ok)` (2026-12-17) | Full 1.0 dataset (5 biomes, 10 weather, 42 tiles, 30 telegraphs, 4 walls, 141 items, 99 recipes, 15 statuses, 18 skills, 20 enemies, 5 bosses, 25 loot, 6 NPCs, 17 quests, 4 crops, 4 fish tables), 8 resource defs + `ContentDB` cross-validation + 1.0 minimums, pure simulation/content systems + terrain/structures integration; evidence in `docs/PHASE_5_REPORT.md` |
| 6 — UI and Presentation | Complete — pending user gate review (2026-12-18) | Headless-verifiable scope: expanded `SettingsStore` + `App` autoload/quality tiers; EN/TH catalogs + `LocalizationService` + OFL fonts; 464-entry asset manifest (462 placeholders + 2 fonts) + generators + validator checks; `InputBindings`/`InputRouter`/`TouchLayout`/`UiLayout`; `AudioDirector`/`PresentationDirector` state/policy; `GameUI`/`GameSession` full screen flow; 4 new test files (34 tests / 7,940 assertions), full suite 126/548,206/26, benchmark, validator, boot smoke; evidence in `docs/PHASE_6_REPORT.md` |
| 7 — Quality Assurance | Not started | Requires user `(ok)` at the Phase 6 gate; includes real display/rendering and device testing |
| 8 — Platform Support | Not started | — |
| 9 — Release Preparation | Not started | — |

## What exists now (verified headlessly)

- Local independent Git repository at `/data/user/0/ai.antigem/files/home/projects/TerrariaLike-GameStudio`; public GitHub repository `https://github.com/perpeppeper2-ctrl/TerrariaLike-GameStudio` (MIT, `main`).
- Phase 0–6 design, architecture, schema, plan, and ADR documents plus plans/reports `docs/PHASE_2_PLAN.md` … `docs/PHASE_6_PLAN.md`, `docs/PHASE_2_REPORT.md` … `docs/PHASE_6_REPORT.md`.
- **Godot `4.8-stable` runtime (outside repo):** official Linux arm64 non-mono release archive, archive SHA-512 verified against `SHA512-SUMS.txt`, extracted to `~/tools/godot/Godot_v4.8-stable_linux.arm64`; runs headless through the glibc loader. Editor import/GUI rendering remain unusable/unverified here.
- **Godot project (`game/`):**
  - `project.godot`: main scene `res://world/test_map.tscn`, version `0.3.0`, 640×360 viewport, `canvas_items`/`expand`, nearest texture filter, 60 Hz physics, 24 input actions (keyboard/mouse/controller).
  - Autoloads: exactly the 5 final autoloads — `SettingsStore`, `ContentDB`, `GameEvents`, `SaveService`, `App`.
  - **Core/settings/App (Phase 6):** `SettingsStore` with 30 schema-1 keys (video/UI/audio/controls/accessibility/language/gameplay), enum/range/resolution/binding/touch-layout sanitization, `.bak` recovery, `reset_prefix`; `App` quality tiers (`desktop` high/medium/low = 400/250/80 particles, 48/24/12 lights, 16/12/8 SFX voices, 1.0/0.75/0.5/0.25 weather, 3/2/1 parallax; `android` high/medium/low = 250/250/80, 24/24/12, 12/12/8, 0.75/0.5/0.25, 2/1/1; `auto` = high on desktop, Android memory ≥6144→high / ≥3072→medium / else low), live setting application to audio/display intents/accessibility/locale/device and background-pause policy.
  - **Localization/fonts (Phase 6):** `LocalizationService` loading `strings.{en,th}.json` (1116 keys each: 660 content + 416 `ui.*` + 40 `caption.*`; EN/TH key and placeholder parity), English fallback and missing-key log; OFL 1.1 `Silkscreen-Regular.ttf` (Latin) + `Sarabun-Regular.ttf` (Thai+Latin) loaded at runtime with OFL texts committed. Thai translations are project-drafted and pending native-speaker review.
  - **Asset manifest/placeholders (Phase 6):** `game/assets/art_manifest.json` = 464 entries: 462 `placeholder` original generated assets (141 item icons, 15 status icons, 72 UI icons, 14 UI panels, 1 tileset, 5 parallax, 32 sprites, 40 VFX, 119 SFX, 11 music, 12 ambience) + 2 `final` OFL fonts; deterministic generators `tools/generate_phase6_assets.py`, `tools/generate_phase6_localization.py`; `icon_ref` patched on 141 item + 15 status `.tres`; `ContentDB.validate_assets_and_localization` / validator report `asset_loc_errors=0`.
  - **Input/touch/layout (Phase 6):** `InputBindings` (snapshot physical `InputMap` defaults, validated keyboard/mouse/controller overrides, duplicate/conflict rejection, reset, settings persistence), `InputRouter` (hold/toggle primary, cursor/stick/drag aim, keyboard/mouse + controller + touch merge, device glyphs/prompts, touch primary edge semantics), `TouchLayout` (safe-area logical rects, 48 px minimum targets, handedness, button size/alpha, custom normalized positions, overlap checks), `UiLayout` (logical 640×360 viewport scaling, safe-area conversion, guarded non-overlap HUD layout).
  - **Audio/presentation state (Phase 6):** `AudioDirector` (buses Master/Music/Ambience/SFX/UI, pooled 16-voice SFX resized per tier, music crossfade, ambience layers, settings volumes, pause/background pause, bounded localized critical captions with dedupe); `PresentationDirector` (quality-tier particle/light/parallax budgets, critical VFX eviction, weather multiplier, day/night+weather tint, screen-shake modes, damage numbers, flashing-reduction window, vibration toggle, animation clip/frame selection). **State/policy tested only; no audio played/heard and no GPU rendering.**
  - **UI/session (Phase 6):** `GameUI` code-built screens using translation keys and manifest textures: main menu, slots, world setup, recovery, settings tabs (video/audio/controls/accessibility/language/gameplay), HUD (vitals/hotbar/quest tracker/statuses/system buttons/save status/toast/captions/touch overlay on touch devices), pause (resume/help/save/settings/save-quit/slots/main menu), inventory (backpack/hotbar/chest grids, crafting with category/craftable filters, equipment/quick-move/drop/split), trade, NPC, quest map/log/notice, death countdown/respawn, help, tutorial hint. `GameSession` wires flow, slot listing/deletion confirmation/recovery, starter kit, inventory/equipment/crafting/chest, trade/NPC/quests, hints, death/respawn, time-weather stepping, 300 s autosave timer, settings→audio/presentation/router live updates, and save/load calls. `test_map.gd` mounts UI/session/audio/presentation and calls `session.tick(delta)`.
  - **World/content/gameplay foundation (Phases 2–5, unchanged):** `StableHash`, `TerrainGenerator` (Standard 2048×512 / Large 4096×768, 5 biomes, structures, ores, arenas incl. Hollow Deep access shaft), `ChunkData`/`ChunkStreamer`/`ChunkRenderer`/`WorldState`/`InteractionService`; `SaveService`/`SaveRepository`/`SaveSchema`/`ChunkCodec` (4 slots, zstd chunks, atomic rotation, 2 backups, recovery, migrations); `InventoryContainer`/`EquipmentState`/`CraftingService`/`DamageResolver`/`HealthComponent`/`HazardSystem`/`StatusEffectDef`/`EnemyRuntime`/`LootTableDef`/`PlayerProgression`/`SkillDef`; `TimeWeather`/`SpawnDirector`/`LiquidSimulator`/`HousingValidator`/`CropSystem`/`FishingSystem`/`BossRuntime`/`NpcRuntime`/`TradeService`/`QuestLog`/`WorldStructures`; complete 1.0 `.tres` content (`tiles=42 walls=4 items=141 recipes=99 statuses=15 skills=18 biomes=5 weather=10 enemies=20 bosses=5 loot=25 npcs=6 quests=17 crops=4 fish_tables=4`, 30 telegraphs).
- **Tests:** engine-native headless runner `tests/run_tests.gd`; **126 tests / 548,206 assertions / 26 files pass**; new Phase 6 files `test_phase6_core.gd` (9/6,447), `test_phase6_input_layout.gd` (8/779), `test_phase6_audio_presentation.gd` (7/208), `test_phase6_ui_session.gd` (10/506); selfcheck in `tests/selfcheck/` exits non-zero (1).
- **Tools:** `tools/validate_content.gd` passes (`tiles=42 walls=4 items=141 recipes=99 statuses=15 skills=18 biomes=5 weather=10 enemies=20 bosses=5 loot=25 npcs=6 quests=17 crops=4 fish_tables=4 errors=0 min_errors=0 asset_loc_errors=0`, `1.0 content minimums: PASSED`); generators `tools/generate_phase5_content.gd`, `tools/generate_phase6_assets.py`, `tools/generate_phase6_localization.py`; benchmarks `tools/benchmark_baseline.gd`, `tools/benchmark_phase5.gd`, `tools/benchmark_phase6.gd` (headless state timings recorded in `docs/PHASE_6_REPORT.md` §3).
- **Docs/status updated:** `README.md`, `CHANGELOG.md`, `DEVELOPMENT_STATUS.md`, `docs/ROADMAP.md`, `docs/ARCHITECTURE.md`, `docs/ACCEPTANCE_CRITERIA.md`, `docs/ASSET_LICENSES.md`, `docs/DATA_SCHEMAS.md`, `docs/UI_UX_SPEC.md`, `docs/AUDIO_VFX_PLAN.md`, `docs/PHASE_6_PLAN.md`, `docs/PHASE_6_REPORT.md`, `game/README.md`, `game/assets/README.md`, `tests/README.md`, `tools/README.md`.

## What does not exist yet / remains unverified

- **No display/GPU/rendering verification:** all UI/screens are built and exercised as headless `Control` nodes; pixel layout, fonts/Thai shaping and tone marks, text wrapping/overflow at 80–150% UI scale, contrast, transitions, focus/touch visual feedback, and real window/mobile aspect rendering are unchecked.
- **No physical input or device lifecycle verification:** keyboard/mouse, controller hot-plug/deadzones, real multi-touch contacts, Android back/gesture/safe-area APIs, app background/resume save behavior, and real audio playback/mixing/loudness have not been exercised on a windowed device.
- **No live `WorldRuntime` scene integration:** terrain/chunk streaming, player movement loop, combat/enemies/bosses, NPC schedules, crops/fishing, placeable use triggers, chest loot seeding, and world rendering are not wired to `GameSession`/`GameUI` (`new_world` creates session state over `world = null`; crafting station proximity operates from the hand station; main scene remains the Phase 2 test map with the UI layer mounted). No `ProjectileDef` resources or worker-thread chunk generation exist.
- **No production art/audio/music:** 462 of 464 manifest assets are deterministic generated placeholders (not final art/audio); Thai catalog needs native-speaker review; captions/fonts/audio assets need visual/audio QA.
- **No exported PC/Android build:** export templates, Android SDK/signing/JDK, and device builds are unconfigured; no active CI workflow; real 60 FPS desktop / 30 FPS Android low-tier performance, thermal, and memory ceilings are unmeasured.
- **Packaging caveat:** the `.godot/global_script_class_cache.cfg` workaround is local/gitignored; editor `--import` is broken on this Android/proot host (raw-image/font loading avoids import dependency in tests).
- Multiplayer, world events/disasters, automation, vehicles, space, and other long-term features remain post-1.0 backlog only.

## Verified environment (2026-12-16, unchanged)

- Host: Android 16 userspace, aarch64 (arm64-v8a), Linux kernel 6.1, 8 CPU cores, ~11 GiB RAM.
- Tools: Git, GitHub CLI, OpenCode, Node, npm, pnpm, Python (+Pillow for Phase 6 generation), OpenJDK 21, `proot-distro` (Ubuntu 24.04 container).
- Engine: Godot `4.8-stable` Linux arm64 release archive (official, SHA-512 verified), run headless through the glibc loader.
- Apple/Windows/macOS engines, Android export SDK/templates, PC export templates: not installed/verified.

## Verification status

- Automated tests: **126 passed, 0 failed** (`tests/run_tests.gd`, 548,206 assertions, 26 files, exit 0); no `SCRIPT ERROR` lines in filtered logs; intentional failing selfcheck exits 1.
- Content/asset/localization validation: `tools/validate_content.gd` exit 0 with `errors=0 min_errors=0 asset_loc_errors=0` and `1.0 content minimums: PASSED`.
- Boot smoke: headless main scene, 600 frames at fixed-fps 60, exit 0 (no errors/warnings/leaks after filtering host fontconfig/xdg noise; not a display/performance test).
- Headless benchmark: `tools/benchmark_phase6.gd` exit 0 (`docs/PHASE_6_REPORT.md` §3; state/layout timings only, no rendering/GPU/audio output measured).
- Independent review: see `docs/PHASE_6_REPORT.md` §4.
- Device/display/export tests: not run (no display/GUI verification available here; no exports built).

## Blockers / risks

1. **Phase gate:** Phase 7 cannot begin until the user replies `(ok)` after reviewing the Phase 6 report.
2. **Headless-only evidence:** UI flow/layout/input/audio/presentation/budgets are verified only at the headless state/control/intent layer; real display rendering, device input hardware, audio output, lifecycle, and performance remain Phase 7–8 gates.
3. **Live world integration gap:** UI/session gameplay is not yet connected to `WorldRuntime`/chunks/player motor/combat/NPC schedules/crops/fishing/placeables/chest seeding; this is the largest functional gap before a playable build.
4. **Placeholder assets + Thai review:** 462 placeholder assets and project-drafted Thai strings are not release-ready; all placeholders must be replaced/audited before release (Phase 9), with native Thai review and visual typography checks.
5. **Export/toolchain:** editor import crashes on this host, export templates/Android SDK are not set up, and no target hardware FPS/thermal/memory measurements exist.
6. **Test harness caveat:** GDScript runtime errors do not fail the runner by themselves; `SCRIPT ERROR` log greps are part of verification. `t.check` requires two arguments.

## Next step

On user `(ok)` at the Phase 6 gate: begin Phase 7 (Quality Assurance) per `docs/ROADMAP.md` — expanded integration/regression tests, real display/rendering and device QA, bug fixing, and performance profiling. Until then, Phase 7 is not started.
