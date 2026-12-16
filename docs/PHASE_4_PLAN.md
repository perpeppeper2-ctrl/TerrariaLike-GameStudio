# Phase 4 Implementation Plan — Gameplay Systems

**Status:** In progress — started after Phase 3 `(ok)` (2026-12-17).

## Objectives

Deliver the pure, headless-tested gameplay core systems specified in `docs/ROADMAP.md` §Phase 4, `docs/GDD.md` §4/§6–8, `docs/DATA_SCHEMAS.md`, and `docs/ARCHITECTURE.md` §6:
inventory/hotbar/equipment/chests, recipe/station crafting, real-time combat math/statuses/hazards, basic enemies & deterministic loot, player XP/leveling/skill-tree/respec progression, and an end-to-end integration test (`gather → craft → equip → fight → loot`).

## Tasks

| ID | Task | Owner(s) | Depends on | Deliverable / acceptance |
| --- | --- | --- | --- | --- |
| P4-01 | Extend `ItemDef` & `ContentDB` for Phase 4 domains | Technical Architect + Inventory & Crafting Programmer | Phase 3 `(ok)` | Optional category payloads (`tool_data`, `weapon_data`, `armor_data`, `accessory_data`, `consumable_data`, `placeable_data`), `RecipeDef`, `SkillDef`, `StatusEffectDef`, `EnemyDef`, `LootTableDef` loaded and validated in `ContentDB` + `tools/validate_content.gd` |
| P4-02 | Inventory, Hotbar, Equipment & Chests | Inventory & Crafting Programmer | P4-01 | `InventoryContainer` (40 slots = 10 hotbar + 30 backpack, 20-slot chests, stack 200/1, add remainder, atomic remove, split/merge/swap/quick-move/drop count conservation, save serialization) and `EquipmentState` (5 slots + stat aggregation); unit tests (`AC-06`) |
| P4-03 | Crafting Service & Stations | Inventory & Crafting Programmer | P4-01, P4-02 | `CraftingService` (`check`, atomic `craft`, station proximity within 4 tiles, `station.hand` default, `requires_flag`, output-fit guard); unit tests (`AC-07`) |
| P4-04 | Combat, Damage, Status Effects & Hazards | Gameplay Programmer | P4-01, P4-02 | `DamageRequest`, `DamageResult`, `DamageResolver` (80% cap, min 1, fall damage), `HealthComponent` (0.5 s/0.2 s i-frames, 1 Hz DoT bypass, Well-Fed replace rule), `HazardSystem` (cold/heat 6 s, drowning 20 s, lava 25 HP/s, Creative exemption); unit tests (`AC-08`, `AC-11`) |
| P4-05 | Basic Enemies & Seeded Loot Tables | AI & NPC Programmer | P4-01, P4-04 | `LootTableDef` deterministic seeded rolls, `EnemyRuntime` fixed-tick patrol/chase/attack state machine with windup/active/recovery/cooldown and XP/loot drops; unit tests (`AC-09` baseline) |
| P4-06 | Player Progression, Skill Trees & Campfire Respec | Gameplay Programmer | P4-01 | `PlayerProgression` (level 1–30, XP curve `100 + 50*(L-1)`, +5 HP/+2 stamina/+2 mana & refill, 29 skill points, 3 disciplines, tier prerequisite/cycle checks, atomic 100 Lumen respec within 4 tiles of lit `station.campfire`); unit tests (`AC-05`) |
| P4-07 | Phase 4 Sample Content & Integration Loop | Inventory & Crafting + Gameplay + QA Engineer | P4-01..P4-06 | Representative Phase 4 `.tres` items/tiles/recipes/statuses/skills/enemies/loot tables; optional `InteractionService` inventory sink; integration test `gather → craft → equip → fight → loot` |
| P4-08 | Verification, Independent Review & Phase 4 Gate | QA Engineer + Senior Code Reviewer + Game Director | P4-01..P4-07 | Full headless tests, content validator, boot smoke, `docs/PHASE_4_REPORT.md`, status/changelog updates, independent review, request `(ok)` |

## Explicitly out of Phase 4

- Procedural ores, structures, skyreach islets, full 20-enemy/5-boss/6-NPC/≥50-recipe 1.0 content counts, day/night/weather simulation, farming/fishing (Phase 5).
- UI screens/HUD/menus, localization tables, audio/VFX playback, touch/controller input (Phase 6).
- PC/Android exports and device profiling (Phases 7–8).
