# Roadmap — Phases 0–9

Each phase ends with a gate: exit criteria met, status/docs updated, and the user replies `(ok)` before the next phase starts. No phase may skip its gate; if a phase is skipped or reordered, the reason must be documented and approved.

## Phase 0 — Project Initialization (COMPLETE — approved by user `(ok)`)

- Inspect environment, tools, GitHub connection, and existing repository state.
- Evaluate Godot 4 vs Unity; recommend an engine with technical justification.
- Prepare local/public repository structure, license, contributor docs, agent definitions, skills, commands, and initial documentation.

**Exit criteria (met):** environment/decision records written, repository initialized with Phase 0 bootstrap commit, docs reflect that no gameplay exists. See `docs/PHASE_0_REPORT.md`. User approved Phase 0 by replying `(ok)`; ADR-0001 is accepted.

## Phase 1 — Game Design & Architecture (COMPLETE — approved by user `(ok)` at the Phase 1 gate, 2026-12-16)

- Finalize GDD: core loop, vertical-slice scope, progression, combat/crafting, content taxonomy, boss roster design approach.
- Finalize technical specification, module architecture, data schemas, save schema, performance budgets, test strategy.
- ADRs for language, data format, save format, input abstraction, multiplayer scope, test tooling.
- Define phase/milestone acceptance criteria and requirement traceability.

**Exit criteria (met; approved 2026-12-16):** design/architecture docs complete and internally reviewed, decisions recorded as ADRs and accepted, no runtime code at gate time. Evidence: `docs/PHASE_1_REPORT.md`; plan: `docs/PHASE_1_PLAN.md`.

## Phase 2 — Core Foundation (COMPLETE — continued into Phase 3)

- Install/verify Godot `4.8-stable` headless in this environment (with documented device limitations); initialize the Godot project.
- Player controller: horizontal movement, variable jump with coyote time/buffer, axis-separated tile collision, camera follow.
- Tile system foundation and batched per-chunk test-map rendering.
- Settings/content skeleton, partial data validator, headless runner, and logic baseline measurement.

**Exit criteria (met pending user approval):** headless movement/collision test slice on a test map, 34 headless tests passing, baseline numbers recorded, no save/load claimed. Evidence: `docs/PHASE_2_REPORT.md` (independent review findings resolved); plan: `docs/PHASE_2_PLAN.md`.

## Phase 3 — World Systems (COMPLETE — approved by user `(ok)`, 2026-12-17)

- Chunk management and streaming (`ChunkStreamer` load 3 / unload 5, pending dirty memory).
- Procedural terrain generation with seeds (`TerrainGenerator`, `StableHash`).
- Mining, block placement, resource collection (`InteractionService`, tool/tier gating).
- World persistence: dirty chunks, atomic saves, backups, recovery tests (`SaveService`, `SaveRepository`, `SaveSchema`, `ChunkCodec`).

**Exit criteria (met for Phase 3 pure-systems subset pending user approval):** deterministic generation verified across fixture seeds/sizes, edit + save/load round-trip tests pass, corruption matrix/backup recovery/v0→v1 migration tested, chunk boundaries tested (`docs/PHASE_3_REPORT.md`). Ores, structures, skyreach islets, liquid flow simulation, and `WorldRuntime` scene integration remain Phase 4–5 work.

## Phase 4 — Gameplay Systems (COMPLETE — approved by user `(ok)`, 2026-12-17)

- Inventory, item registry, stacking, hotbar, equipment (`InventoryContainer`, `EquipmentState`).
- Crafting recipes/workstations (`CraftingService`, `RecipeDef`).
- Combat: health, damage, i-frames, statuses, hazards, basic enemies and drops (`DamageResolver`, `HealthComponent`, `HazardSystem`, `EnemyRuntime`, `LootTableDef`).
- Player progression foundation (`PlayerProgression`, `SkillDef`).

**Exit criteria (met for Phase 4 pure-systems subset pending user approval):** integration tests for gather → craft → equip → fight → loot, balance baseline, no placeholder logic presented as complete (`docs/PHASE_4_REPORT.md`). Full 1.0 content counts and `WorldRuntime` scene integration remain Phase 5–6 work.

## Phase 5 — World Content (COMPLETE — pending user gate review)

- Biomes, caves, structures, hazards, day/night/weather.
- Enemy variety, spawn management, NPC foundation (schedules/trade).
- Quest/notice-board content, NPC schedules/trade, and progression flags as scoped in `docs/GDD.md`.
- Multiplayer, world events/disasters, and other post-1.0 systems remain out of 1.0 scope per ADR-0006; no hooks are built for them.

**Exit criteria (met for Phase 5 pure systems/data, headless-verified pending user approval):** full 1.0 content dataset validated (`errors=0 min_errors=0`), biome/world generation and structures tested across 3 seeds × Standard/Large, 20 enemies/5 bosses/6 NPCs/quests/crops/fishing/time/weather/liquid/housing/spawning logic tested, headless CPU logic measurements recorded (`docs/PHASE_5_REPORT.md`), scope matches approved GDD. `WorldRuntime` scene wiring, rendering/UI, worker-thread chunk offload, and exports remain later phases.

## Phase 6 — UI and Presentation (COMPLETE — approved by user `(ok)` 2026-12-19)

- Main/pause/settings menus, HUD, inventory/crafting/equipment/map UI.
- Responsive touch controls, safe areas, keyboard/mouse/controller input.
- Animation integration, audio system, VFX/lighting/weather polish.
- Localization scaffolding (English/Thai at minimum) and accessibility options.

**Exit criteria (met for the headless-verifiable scope pending user approval):** UI flow tests cover desktop and Android-size/safe-area layouts, input modes (keyboard/mouse/controller/touch) and rebinding are verified at the intent/state layer, accessibility settings drive App/audio/presentation/UI state, and audio/VFX/particle/light/voice budgets are measured as headless logic timings in `docs/PHASE_6_REPORT.md`. Real display/rendering, physical input hardware, audio output, Thai typography, live `WorldRuntime` integration, and PC/Android device checks remain unverified for Phases 7–8.

## Phase 7 — Quality Assurance (COMPLETE headless scope — approved by user `(ok)` 2026-12-19)

- Automated unit/integration/regression tests expanded and run.
- Gameplay test passes, bug fixing, performance profiling and optimization.
- Memory-leak/long-session checks, thermal/battery checks on Android, save recovery stress tests.
- Record measured before/after results and device details.

**Exit criteria:** no open blocker/critical bugs, acceptance criteria traceability passes, performance results measured (not assumed), known issues documented.

## Phase 8 — Platform Support (PARTIAL headless scope — exports BLOCKED locally; review `APPROVE`, approved by user `(ok)` 2026-12-19)

- PC export builds (Windows/Linux as agreed).
- Android export/APK/AAB builds, signing via secure environment, install/run verification.
- Input/UI adaptation across screen sizes/aspect ratios; performance verification on target hardware tiers.

**Post-Phase 8 live-world continuation (headless scope):** `WorldRuntime` now streams terrain via `TestMap`, binds player/camera, supports tile/wall place+mine and dirty-chunk persistence through `GameSession`, filters touch aim/press against `TouchLayout` while ignoring emulated mouse from touch, and draws chunks procedurally in the render path (no display/GPU verification). Live combat/enemies/bosses, NPC schedules, crops/fishing, chest seeding, and exports remain open.

**Exit criteria:** successful installs and smoke tests on target platforms, package sizes/performance recorded, signing secrets excluded from git. **Not met locally:** no export templates/SDK/keystore, so no artifact was built or installed; headless platform scaffolding and lifecycle/safe-area/security tests are complete and approved, with exports/device runs still blocked.

## Phase 9 — Release Preparation (IN PROGRESS — headless release audit complete; RELEASE BLOCKED)

- Release builds, versioning, changelog, documentation, license/dependency audit.
- Final QA and known-issues list, GitHub release preparation.
- Confirm no placeholder is presented as final, assets have provenance, backups/migrations tested.

**Progress (2026-12-19):** `tools/validate_release.py`, `docs/RELEASE_CHECKLIST.md` (`Release status: BLOCKED`), `docs/KNOWN_ISSUES.md`, `docs/RELEASE_NOTES_DRAFT.md` (unpublished draft), `docs/ASSET_LICENSES.md` Phase 9 audit, clean-checkout headless suite 140/548,593/29, full validators/benchmark/soak/boot smoke pass; evidence in `docs/PHASE_9_REPORT.md`. **Follow-up (2026-12-20):** templates/SDK were already installed; a headless PCK/APK pipeline produced local unpublished Linux/Windows/Android artifacts under gitignored `dist/` (Linux boot headless OK; signed Android APK not installed/tested), with details in `docs/RELEASE_PREP_REPORT.md`. **Still not met:** 462 placeholders remain; Android APK not device-tested (automation service/Shizuku/ADB unavailable); placeholder package ID + default Godot icon; no AAB; Windows unexecuted; no device/display/audio/Thai verification; no CI. No tag or release was published.

**Exit criteria:** release checklist complete, approval obtained, release artifacts reproducible/documented. Do not publish a release without approval.

## Post-1.0 / expansion backlog

These are part of the long-term vision but not automatically in the first release: full multiplayer/PvP/guilds, cloud save/marketplace, automation factories and power networks, vehicles/space exploration/space stations, multi-dimension/time travel, large-scale civilization/economy simulation, mod support, custom dungeon sharing, photo mode, replay, full 136-boss roster, console/controller-specific expansions. Scope for 1.0 is decided in Phase 1 and documented honestly.
