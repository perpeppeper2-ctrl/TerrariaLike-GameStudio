# Ultimate 2D Sandbox Adventure

Repository: `TerrariaLike-GameStudio` (working repository name)

An original 2D pixel-art sandbox survival, crafting, building, exploration, and action RPG for PC and Android. The project is inspired by the sandbox genre only; it must not copy source code, assets, characters, music, maps, or distinctive content from any existing game.

## Current status

- **Phase 0 (Project Initialization): COMPLETE — approved by user `(ok)`.**
- **Phase 1 (Game Design & Architecture): COMPLETE — awaiting user `(ok)` at the Phase 1 gate.**
- **Phase 2 (Core Foundation): NOT STARTED — blocked by the Phase 1 gate.**
- **Playable build:** none yet. `game/` is intentionally a placeholder until Phase 2.
- **Tests:** none yet; there is no runtime code to test. Verification actually performed in Phase 1 is recorded in [`docs/PHASE_1_REPORT.md`](docs/PHASE_1_REPORT.md).

Nothing in this repository should be read as implemented gameplay unless it exists in `game/` and has passing tests.

## Engine direction

Accepted engine (ADR-0001, approved with Phase 0): **Godot 4.x**, pinned to **`4.8-stable`**, using **typed GDScript** (ADR-0002, proposed). Godot is not installed in the current environment yet; installation and runtime verification are Phase 2 tasks and may require a fallback documented in [`docs/PHASE_2_PLAN.md`](docs/PHASE_2_PLAN.md).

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
├── game/                     # Godot project (placeholder until Phase 2)
├── tests/                    # Automated tests (placeholder until Phase 2)
├── tools/                    # Development and validation tools (Phase 2+)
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
| [`docs/PHASE_2_PLAN.md`](docs/PHASE_2_PLAN.md) | Proposed next-phase plan (not started) |
| [`docs/PHASE_0_REPORT.md`](docs/PHASE_0_REPORT.md) | Phase 0 environment inspection and evidence |
| [`docs/ASSET_LICENSES.md`](docs/ASSET_LICENSES.md) | Asset provenance and license registry (no assets yet) |
| [`docs/decisions/`](docs/decisions/) | Architecture Decision Records ADR-0001–0007 |

## How to contribute

Read [`AGENTS.md`](AGENTS.md), [`docs/WORKFLOW.md`](docs/WORKFLOW.md), and [`docs/CODING_STANDARDS.md`](docs/CODING_STANDARDS.md) before changing anything. Development proceeds phase by phase; each phase stops and waits for the user's `(ok)` before the next phase starts.

## License

Original project code and documentation are licensed under the MIT License; see [`LICENSE`](LICENSE). Third-party dependencies, tools, and assets keep their own licenses and must be recorded in [`docs/ASSET_LICENSES.md`](docs/ASSET_LICENSES.md) before use.
