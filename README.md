# Ultimate 2D Sandbox Adventure

Repository: `TerrariaLike-GameStudio` (working repository name)

An original 2D pixel-art sandbox survival, crafting, building, exploration, and action RPG for PC and Android. The project is inspired by the sandbox genre only; it must not copy source code, assets, characters, music, maps, or distinctive content from any existing game.

## Current status

- **Phase 0 (Project Initialization): COMPLETE — approved by user `(ok)`.**
- **Phase 1 (Game Design & Architecture): COMPLETE — approved by user `(ok)` at the Phase 1 gate (2026-12-16); ADR-0001–0007 accepted.**
- **Phase 2 (Core Foundation): COMPLETE — continued into Phase 3.** Evidence in [`docs/PHASE_2_REPORT.md`](docs/PHASE_2_REPORT.md).
- **Phase 3 (World Systems): COMPLETE — approved by user `(ok)` (2026-12-17).** Evidence in [`docs/PHASE_3_REPORT.md`](docs/PHASE_3_REPORT.md).
- **Phase 4 (Gameplay Systems): COMPLETE — approved by user `(ok)` (2026-12-17).** Evidence in [`docs/PHASE_4_REPORT.md`](docs/PHASE_4_REPORT.md).
- **Phase 5 (World Content): COMPLETE — approved by user `(ok)` (2026-12-17).** Evidence in [`docs/PHASE_5_REPORT.md`](docs/PHASE_5_REPORT.md).
- **Phase 6 (UI and Presentation): COMPLETE — approved by user `(ok)` (2026-12-19).** Evidence in [`docs/PHASE_6_REPORT.md`](docs/PHASE_6_REPORT.md).
- **Phase 7 (Quality Assurance): COMPLETE (headless-verifiable scope) — approved by user `(ok)` (2026-12-19).** Evidence in [`docs/PHASE_7_REPORT.md`](docs/PHASE_7_REPORT.md).
- **Phase 8 (Platform Support): PARTIAL (headless scope complete; PC/Android exports BLOCKED locally) — independent review `APPROVE`, approved by user `(ok)` (2026-12-19).** Evidence in [`docs/PHASE_8_REPORT.md`](docs/PHASE_8_REPORT.md). Lifecycle save-on-background/resume/close deduplication, Android back-request handling, 7 aspect/cutout safe-area profiles, secret-free export template, and export helper scripts are ready and tested; actual `.exe`/`.x86_64`/`.apk`/`.aab` exports require Godot `4.8-stable` export templates, Android SDK, and a signing keystore outside git.
- **Phase 9 (Release Preparation): IN PROGRESS — headless release audit complete and a headless PCK/APK build pipeline added; local unpublished Linux/Windows/Android artifacts were built under gitignored `dist/`. Release remains BLOCKED by 462 placeholder assets, an Android APK that has not been installed/tested on device, placeholder package ID/default Godot icon, missing AAB, unexecuted Windows build, and unverified device/display/audio/Thai-typography checks. No tag or GitHub release was published.** Evidence in [`docs/PHASE_9_REPORT.md`](docs/PHASE_9_REPORT.md) and [`docs/RELEASE_PREP_REPORT.md`](docs/RELEASE_PREP_REPORT.md); blockers in [`docs/KNOWN_ISSUES.md`](docs/KNOWN_ISSUES.md) and [`docs/RELEASE_CHECKLIST.md`](docs/RELEASE_CHECKLIST.md).
- **Playable build:** no tested/published release build and no display-verified gameplay yet (local artifacts exist under `dist/`, but the Android APK is not installed/tested and Windows is unexecuted). The Godot `4.8-stable` project in `game/` boots headless into the main scene with the headless UI session layer over placeholder art/audio. The post-Phase 8 live-world continuation wires `WorldRuntime` into `TestMap`/`GameSession` for streamed terrain chunks, player movement in the generated world, tile/wall mining and placement, chunk-edit save/load persistence, procedural tile renderer drawing, and touch/mouse aim hooks (headless logic verified only; real rendering/input/audio unverified). It also includes the Phase 3 world/save systems, Phase 4 gameplay systems (`InventoryContainer`, `EquipmentState`, `CraftingService`, `DamageResolver`/`HealthComponent`/`HazardSystem`, `EnemyRuntime`/`LootTableDef`, `PlayerProgression`), the Phase 5 complete 1.0 `.tres` dataset and pure simulation/content modules (`TimeWeather`, `SpawnDirector`, `LiquidSimulator`, `HousingValidator`, `CropSystem`, `FishingSystem`, `BossRuntime`, `NpcRuntime`, `TradeService`, `QuestLog`, `WorldStructures`; `tiles=42 walls=4 items=141 recipes=99 statuses=15 skills=18 biomes=5 weather=10 enemies=20 bosses=5 loot=25 npcs=6 quests=17 crops=4 fish_tables=4`; 30 telegraphs), and the Phase 6 headless UI/settings/App/localization/input-touch/audio-presentation modules with 464 manifest entries (462 generated placeholders + 2 OFL fonts). Live combat/enemies/bosses, NPC schedules, crops/fishing, chest seeding, display/rendering verification, worker-thread chunk generation, and device-verified builds remain open.
- **Tests:** 140 headless unit/integration tests (548,593 assertions across 29 files) pass via the engine-native runner, including `test_world_runtime.gd` for live world wiring/persistence and touch/mouse input filtering; see [`docs/PHASE_8_REPORT.md`](docs/PHASE_8_REPORT.md) §7 for the live-world continuation and blocked export items.

Nothing in this repository should be read as implemented gameplay unless it exists in `game/` and has passing tests.

## Engine

Accepted engine (ADR-0001): **Godot 4.8-stable** (non-mono) with **typed GDScript** (ADR-0002). The official Linux arm64 release archive was downloaded and its SHA-512 verified on 2026-12-16; the extracted binary runs headless in this environment through the glibc loader (a proot Ubuntu import attempt crashed). Editor import and GUI rendering could not be verified here; archive/binary hashes, source URL, and limitations are in [`docs/PHASE_2_REPORT.md`](docs/PHASE_2_REPORT.md).

### Run headless checks (normal desktop checkout)

```sh
godot --headless --path game --import                          # once per checkout (or open the project in the editor)
godot --headless --path game --script ../tests/run_tests.gd    # tests → exit 0 on pass
godot --headless --path game --script ../tools/validate_content.gd
godot --headless --path game --script ../tools/benchmark_baseline.gd
godot --headless --path game --script ../tools/benchmark_phase5.gd
godot --headless --path game --script ../tools/benchmark_phase6.gd   # headless state timings, no rendering/audio output
godot --headless --path game --script ../tools/benchmark_phase7.gd   # Phase 7 B1-B6/B8 headless logic measurements
godot --headless --path game --script ../tools/soak_phase7.gd        # Phase 7 B7 60-min fixed-tick soak
python3 tools/validate_traceability.py                               # AC-01..AC-29 traceability validator
python3 tools/validate_release.py                                    # release readiness/security/license audit (always reports BLOCKED pending blockers/manual sign-off)
godot --headless --path game --fixed-fps 60 --quit-after 600   # boot smoke
```

On this Android device use the glibc-loader invocation documented in `docs/PHASE_2_REPORT.md`; the editor/import step currently crashes here, so a local `.godot/global_script_class_cache.cfg` workaround is needed and described there.

## 1.0 scope summary (planned, not implemented)

Offline single-player for PC and Android; Survival Adventure + Creative Mode; finite seeded worlds (Standard 2048×512 / Large 4096×768) with 5 biomes, 20 regular enemies, 5 original bosses, 6 NPCs, 6 material sets, 19 tools, 21 weapons, 18 armor pieces, 7 accessories, farming/fishing/cooking/alchemy, building, quests, English + Thai, accessibility, and a robust 4-slot local save system. Multiplayer, the full 136-boss roster, automation, vehicles, space, and other long-term features are explicitly deferred post-1.0 backlog. Full details: [`docs/GDD.md`](docs/GDD.md) and [`docs/ACCEPTANCE_CRITERIA.md`](docs/ACCEPTANCE_CRITERIA.md).

## Repository layout

```text
TerrariaLike-GameStudio/
├── AGENTS.md                 # Rules for every AI agent and human contributor
├── README.md
├── LICENSE                   # MIT for original code and documentation
├── CONTRIBUTING.md
├── CHANGELOG.md
├── DEVELOPMENT_STATUS.md     # Source of truth for phase status
├── .opencode/                # OpenCode V2 agents, skills, and commands
├── docs/                     # Design, architecture, roadmap, workflow, decisions
│   └── decisions/            # ADR-0001 … ADR-0007
├── game/                     # Godot 4.8 project (Phase 6 headless UI/session/presentation + Phase 2–5 systems/data)
├── tests/                    # Headless runner, unit tests, fixtures (Phase 2+)
├── tools/                    # Content validator and baseline benchmark (Phase 2+)
└── .github/                  # Issue/PR templates and future CI (no active workflow yet)
```

## Documentation

| Document | Purpose |
| --- | --- |
| [`DEVELOPMENT_STATUS.md`](DEVELOPMENT_STATUS.md) | Current phase, completed work, blockers |
| [`CHANGELOG.md`](CHANGELOG.md) | Version history (unreleased only) |
| [`docs/GDD.md`](docs/GDD.md) | Game design document and 1.0 scope |
| [`docs/WORLD_DESIGN.md`](docs/WORLD_DESIGN.md) | Deterministic world generation, biomes, structures, spawning |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Planned modular Godot architecture and interfaces |
| [`docs/DATA_SCHEMAS.md`](docs/DATA_SCHEMAS.md) | Content definition schemas, IDs, validation rules |
| [`docs/SAVE_FORMAT.md`](docs/SAVE_FORMAT.md) | Save layout, chunk codec, atomicity, backups, recovery, migrations |
| [`docs/TECHNICAL_SPEC.md`](docs/TECHNICAL_SPEC.md) | Technical targets, budgets, platform requirements |
| [`docs/UI_UX_SPEC.md`](docs/UI_UX_SPEC.md) | Screen flow, controls, accessibility, localization |
| [`docs/ART_BIBLE.md`](docs/ART_BIBLE.md) | Original pixel-art visual identity and asset rules |
| [`docs/ART_PRODUCTION_PLAN.md`](docs/ART_PRODUCTION_PLAN.md) | Art requirements, manifest, placeholder/license workflow |
| [`docs/AUDIO_VFX_PLAN.md`](docs/AUDIO_VFX_PLAN.md) | Audio/VFX direction, lists, budgets |
| [`docs/TEST_PLAN.md`](docs/TEST_PLAN.md) | Test levels, fixtures, benchmarks, CI plan |
| [`docs/ACCEPTANCE_CRITERIA.md`](docs/ACCEPTANCE_CRITERIA.md) | Requirement-to-verification traceability for 1.0 |
| [`docs/ROADMAP.md`](docs/ROADMAP.md) | Phases 0–9, exit criteria, expansion backlog |
| [`docs/WORKFLOW.md`](docs/WORKFLOW.md) | 10-step engineering workflow and phase gates |
| [`docs/CODING_STANDARDS.md`](docs/CODING_STANDARDS.md) | GDScript, testing, asset, and git standards |
| [`docs/PHASE_1_PLAN.md`](docs/PHASE_1_PLAN.md) | Phase 1 task plan (completed) |
| [`docs/PHASE_1_REPORT.md`](docs/PHASE_1_REPORT.md) | Phase 1 gate report, checks, decisions, risks |
| [`docs/PHASE_2_PLAN.md`](docs/PHASE_2_PLAN.md) | Phase 2 core-foundation plan (complete pending gate) |
| [`docs/PHASE_2_REPORT.md`](docs/PHASE_2_REPORT.md) | Phase 2 results, commands, baseline numbers, limitations |
| [`docs/PHASE_3_REPORT.md`](docs/PHASE_3_REPORT.md) | Phase 3 results, commands, review findings, limitations |
| [`docs/PHASE_4_REPORT.md`](docs/PHASE_4_REPORT.md) | Phase 4 results, commands, balance baseline, review findings, limitations |
| [`docs/PHASE_5_PLAN.md`](docs/PHASE_5_PLAN.md) | Phase 5 world-content plan |
| [`docs/PHASE_5_REPORT.md`](docs/PHASE_5_REPORT.md) | Phase 5 results, commands, headless CPU measurements, review findings, limitations |
| [`docs/PHASE_6_PLAN.md`](docs/PHASE_6_PLAN.md) | Phase 6 UI/presentation plan |
| [`docs/PHASE_6_REPORT.md`](docs/PHASE_6_REPORT.md) | Phase 6 results, commands, headless state measurements, review findings, limitations |
| [`docs/PHASE_7_PLAN.md`](docs/PHASE_7_PLAN.md) | Phase 7 quality-assurance plan |
| [`docs/PHASE_7_REPORT.md`](docs/PHASE_7_REPORT.md) | Phase 7 results, bug closures, B1–B8 headless measurements, soak results, limitations |
| [`docs/PHASE_8_PLAN.md`](docs/PHASE_8_PLAN.md) | Phase 8 platform-support plan |
| [`docs/PHASE_8_REPORT.md`](docs/PHASE_8_REPORT.md) | Phase 8 lifecycle/safe-area/export scaffolding results & blocked export/device checks |
| [`docs/PLATFORM_BUILD_GUIDE.md`](docs/PLATFORM_BUILD_GUIDE.md) | Reproducible PC/Android export setup & security checklist |
| [`docs/PHASE_0_REPORT.md`](docs/PHASE_0_REPORT.md) | Phase 0 environment inspection and evidence |
| [`docs/ASSET_LICENSES.md`](docs/ASSET_LICENSES.md) | Asset provenance and license registry (462 generated placeholders + 2 OFL fonts; no final art/audio yet) |
| [`docs/decisions/`](docs/decisions/) | Architecture Decision Records ADR-0001–0007 |

## How to contribute

Read [`AGENTS.md`](AGENTS.md), [`docs/WORKFLOW.md`](docs/WORKFLOW.md), and [`docs/CODING_STANDARDS.md`](docs/CODING_STANDARDS.md) before changing anything. Development proceeds phase by phase; each phase stops and waits for the user's `(ok)` before the next phase starts.

## License

Original project code and documentation are licensed under the MIT License; see [`LICENSE`](LICENSE). Third-party dependencies, tools, and assets keep their own licenses and must be recorded in [`docs/ASSET_LICENSES.md`](docs/ASSET_LICENSES.md) before use.
