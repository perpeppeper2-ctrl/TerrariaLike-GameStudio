# Phase 5 Implementation Plan — World Content

**Status:** Complete — pending user gate review (2026-12-17). All tasks P5-01…P5-06 executed; results in `docs/PHASE_5_REPORT.md`.

## Objectives

Deliver all Phase 5 world content systems, simulation directors, and the complete 1.0 data dataset per `docs/ROADMAP.md` §Phase 5, `docs/GDD.md` §5–9 & §11, `docs/WORLD_DESIGN.md`, `docs/DATA_SCHEMAS.md`, `docs/ARCHITECTURE.md`, and `docs/ACCEPTANCE_CRITERIA.md`, without adding deferred post-1.0 multiplayer/world-event hooks (ADR-0006).

## Tasks

| ID | Task | Owner(s) | Depends on | Deliverable / acceptance |
| --- | --- | --- | --- | --- |
| P5-01 | Phase 5 Resource Definitions & Full `ContentDB` | Technical Architect + Content | Phase 4 `(ok)` | `WallDef`, `BiomeDef`, `WeatherDef`, `BossDef`, `NpcDef`, `QuestDef`, `CropDef`, `FishTableDef`; `ContentDB` loads/cross-validates all domains + 1.0 minimum counts in `tools/validate_content.gd` |
| P5-02 | Full 1.0 Content Dataset (`.tres`) | Game Designer + World Designer | P5-01 | 5 biomes, 10 weather defs, 6 material sets, 19 tools, 21 weapons, 18 armor, 7 accessories, 8 stations, 20 placeables, 4 crops, 6 fish + 4 fish tables, 8 meals, 6 potions, ≥50 recipes, 18 skills, 20 enemies, 5 bosses, 6 NPCs, 5 main + 6 side + 6 notice quests |
| P5-03 | World Simulation Systems | World Systems Programmer | P5-01 | `TimeWeather` (20-min cycle, dawn, 240–480 s weather + 5 s cue), `HousingValidator` (300-tile flood-fill + reasons), `SpawnDirector` (caps 8/14/12/18, safe zones, boss pause), `LiquidSimulator` (4 Hz bounded flow, water+lava→basalt), `CropSystem`, `FishingSystem` |
| P5-04 | Terrain Ores, Skyreach Islets, Structures & Boss Arenas | World Designer + World Systems | P5-03 | `WorldStructures` + `TerrainGenerator` ore/structure/skyreach/arena integration (6 cabins + 4 Large, ≥4+2 shrines, ≥2 Ruined Works, 5 Boss Arenas incl. Hollow Deep shaft + flood-fill validation) across `phase1-alpha/bravo/charlie` |
| P5-05 | Bosses, NPCs, Trade & Quests | AI & NPC Programmer | P5-01, P5-03 | `BossRuntime` (phases, telegraphs, arena seal/reopen, ≤6 adds, defeat flags), `NpcRuntime` (recruit/house/schedules/5 s teleport), `TradeService` (25% sell, dawn restock, atomic trade), `QuestLog` (main/side/daily notice rotation) |
| P5-06 | Verification, CPU Budget Check & Phase 5 Gate | QA Engineer + Senior Code Reviewer + Lead | P5-01..P5-05 | Unit/integration tests for every Phase 5 system, 1.0 `validate_content.gd` pass, headless CPU budget measurements for enemies/NPCs/generation, `docs/PHASE_5_REPORT.md`, status/changelog updates, request `(ok)` |
