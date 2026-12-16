# Ultimate 2D Sandbox Adventure

Repository: `TerrariaLike-GameStudio` (working repository name)

An original 2D pixel-art sandbox survival, crafting, building, exploration, and RPG game for PC and Android. The project is inspired by the sandbox genre only; it must not copy source code, assets, characters, music, maps, or distinctive content from any existing game.

## Current status

- **Phase 0 (Project Initialization): COMPLETE — awaiting human `(ok)`**
- **Phase 1 (Game Design & Architecture): NOT STARTED**
- **Playable build:** none yet. `game/` is intentionally a placeholder until Phase 2.
- **Tests:** none yet; there is no runtime code to test. Verification steps executed in Phase 0 are listed in [`docs/PHASE_0_REPORT.md`](docs/PHASE_0_REPORT.md).

Nothing in this repository should be read as implemented gameplay unless it exists in `game/` and has passing tests.

## Engine direction

Recommended and specified: **Godot 4.x**, targeting the current stable release `4.8-stable`, using typed **GDScript**. The ADR is [`docs/decisions/0001-engine-selection.md`](docs/decisions/0001-engine-selection.md). Godot is not installed in the current environment yet; installation and verification are Phase 2 tasks.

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
├── game/                     # Godot project (Phase 2+)
├── tests/                    # Automated tests (Phase 2+)
├── tools/                    # Development and pipeline tools
└── .github/                  # Issue/PR templates and future CI
```

## Documentation

| Document | Purpose |
| --- | --- |
| [`docs/GDD.md`](docs/GDD.md) | Game design draft and scope baseline |
| [`docs/ART_BIBLE.md`](docs/ART_BIBLE.md) | Original pixel-art visual identity and asset rules |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Planned modular Godot architecture |
| [`docs/TECHNICAL_SPEC.md`](docs/TECHNICAL_SPEC.md) | Technical requirements, data formats, performance targets |
| [`docs/ROADMAP.md`](docs/ROADMAP.md) | Phases 0–9, exit criteria, and expansion backlog |
| [`docs/WORKFLOW.md`](docs/WORKFLOW.md) | 10-step engineering workflow and phase gates |
| [`docs/CODING_STANDARDS.md`](docs/CODING_STANDARDS.md) | GDScript, testing, asset, and git standards |
| [`docs/PHASE_1_PLAN.md`](docs/PHASE_1_PLAN.md) | Proposed plan for the next phase |
| [`docs/PHASE_0_REPORT.md`](docs/PHASE_0_REPORT.md) | Environment inspection and Phase 0 evidence |
| [`docs/ASSET_LICENSES.md`](docs/ASSET_LICENSES.md) | Asset provenance and license registry (empty so far) |
| [`DEVELOPMENT_STATUS.md`](DEVELOPMENT_STATUS.md) | Current phase, completed work, blockers |
| [`CHANGELOG.md`](CHANGELOG.md) | Version history (unreleased only) |

## How to contribute

Read [`AGENTS.md`](AGENTS.md), [`docs/WORKFLOW.md`](docs/WORKFLOW.md), and [`docs/CODING_STANDARDS.md`](docs/CODING_STANDARDS.md) before changing anything. Development proceeds phase by phase; each phase stops and waits for the user's `(ok)` before the next phase starts.

## License

Original project code and documentation are licensed under the MIT License; see [`LICENSE`](LICENSE). Third-party dependencies, tools, and assets keep their own licenses and must be recorded in [`docs/ASSET_LICENSES.md`](docs/ASSET_LICENSES.md) before use.
