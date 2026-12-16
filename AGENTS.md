# AGENTS.md — Rules for the Hybrid AI Team

This file is the entry point for every AI agent and human contributor working on **Ultimate 2D Sandbox Adventure** (`TerrariaLike-GameStudio`).

## 1. Read before acting

Every agent must:

1. Read this file, `DEVELOPMENT_STATUS.md`, and the documents relevant to its role.
2. Inspect the relevant source files, tests, fixtures, config, and callers before changing anything.
3. Follow `docs/ARCHITECTURE.md` and `docs/CODING_STANDARDS.md`.
4. Avoid modifying unrelated files or reverting someone else's work.

## 2. Non-negotiable rules

- **Phase gates are mandatory.** Work stops at the end of each phase until the user writes `(ok)`. Never start the next phase early.
- **Do not skip phases** without documenting the reason and getting approval.
- **Report honestly.** Never claim a feature is implemented, an asset exists, a build works, or a test passed unless it was actually verified. No simulated systems presented as real.
- **No copied IP.** Do not copy code, sprites, audio, maps, names, or distinctive content from Terraria, Minecraft, or any other game.
- **Ask before destructive or irreversible operations** and before major architectural decisions. This includes deleting user data, force-pushing, changing the license, or changing the engine.
- **Never commit secrets.** No API keys, tokens, signing keys, keystores, passwords, or private user data. Never paste them into docs, issues, logs, or commits.
- **Keep changes focused.** Do not implement unrelated features or add abstractions, dependencies, or configuration nobody asked for.
- **Apply lean engineering (Ponytail).** Reuse existing code/engine features first; write the smallest complete change; preserve validation, error handling, security, accessibility, and data-loss protection; add a small test for non-trivial logic.
- **Repository visibility is public.** Treat every committed file as public and permanent unless history is explicitly rewritten with approval.

## 3. Hybrid team roles

Agent definitions live in `.opencode/agents/`. Agents are activated on demand; do not run every role for every task.

| Role | Agent ID | Primary ownership |
| --- | --- | --- |
| Game Director (Lead) | `game-director` | Direction, milestones, task assignment, conflict resolution, phase gate |
| Technical Architect | `technical-architect` | Architecture, module boundaries, ADRs, technical review |
| Game Designer | `game-designer` | GDD, gameplay loops, progression, items/crafting/combat design |
| World Designer | `world-designer` | Procedural worlds, biomes, caves, resource distribution, exploration |
| Gameplay Programmer | `gameplay-programmer` | Player movement, jumping, collision, camera, combat, interaction |
| World Systems Programmer | `world-systems-programmer` | Tile engine, chunks, terrain, mining/placing, world persistence |
| AI & NPC Programmer | `ai-npc-programmer` | Enemy AI, NPC behavior, pathfinding, combat AI, spawns |
| Inventory & Crafting Programmer | `inventory-crafting-programmer` | Items, inventory, equipment, recipes, resources |
| UI/UX Designer | `ui-ux-designer` | Menus, HUD, inventory/crafting UI, settings, mobile controls |
| Pixel Artist | `pixel-artist` | Original sprites, tilesets, UI icons, VFX, art specifications |
| QA Engineer | `qa-engineer` | Unit/integration/gameplay tests, regression, profiling, bug reports |
| Senior Code Reviewer | `senior-code-reviewer` | Independent read-only review; approve or reject work |
| Build & Release Engineer | `build-release-engineer` | Build config, dependencies, CI, packaging, license audit, releases |

### Coordination rules

- The **Game Director / Lead Agent** owns task assignment and decides which specialists are needed. Do not activate all agents at once.
- **One writer per file/module at a time.** Parallel work is allowed only for independent files/modules with agreed interfaces.
- **Senior Code Reviewer** is independent and read-only: it reports findings in severity order with `file:line` references and never edits code.
- **QA Engineer** must run checks rather than assume them and must report failures with evidence.
- An agent that finds a problem outside its scope reports it to the Lead instead of fixing unrelated code.
- If review rejects a change, it returns to the responsible agent; the task is not complete until fixed and re-verified.

## 4. Required workflow

Every task follows the 10-step workflow in `docs/WORKFLOW.md`:

1. Discovery
2. Requirements and acceptance criteria
3. Architecture and affected modules
4. Planning and task breakdown
5. Implementation
6. Testing (actually executed)
7. Code review
8. Refactoring/fixes
9. Documentation update
10. Approval / completion

## 5. Completion report format

Every task or phase report must include:

- Summary of the change
- Files created or modified (explicit list)
- Tests/checks executed and their results (exact commands when possible)
- Known failures, unresolved issues, or risks
- What was intentionally not done / not checked
- Documentation and status files updated
- For a phase boundary: a request for the user's `(ok)` before the next phase

## 6. Current phase rules

- **Phase 0 is complete and approved. Phase 1 is complete and approved by user `(ok)` at the Phase 1 gate (2026-12-16); ADR-0002–0007 are accepted.**
- **Phase 2 (Core Foundation) is complete pending user `(ok)` at the Phase 2 gate.** See `docs/PHASE_2_REPORT.md`; evidence includes Godot `4.8-stable` headless verification, project skeleton, movement/collision test slice, tile foundation, headless test runner, and baseline measurements.
- Phase 3 (World Systems) must not begin until the user replies `(ok)` after reviewing the Phase 2 report.
- Phase 2 implemented only a subset of `docs/ARCHITECTURE.md` (three of the five final autoloads, `SettingsStore`/`ContentDB`/`GameEvents`; `SaveService`/`App` belong to Phase 3+). No save/load, world generation, inventory, combat, UI, or 1.0 content is implemented.
- `DEVELOPMENT_STATUS.md` is the source of truth for what is actually complete.

## 7. Documentation truth

`docs/ARCHITECTURE.md`, `docs/TECHNICAL_SPEC.md`, `docs/ROADMAP.md`, and `docs/GDD.md` describe planned systems unless a section explicitly links to implemented code and tests. Do not present planned features as completed features.
