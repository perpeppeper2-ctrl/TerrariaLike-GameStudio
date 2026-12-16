# Development Status

**Last updated:** 2026-12-16
**Current phase:** Phase 1 — Game Design & Architecture: **COMPLETE, awaiting user `(ok)`**
**Next phase:** Phase 2 — Core Foundation: **NOT STARTED** (blocked by Phase 1 gate)
**Build status:** No playable build. No runtime code. No automated tests exist yet.

## Phase tracker

| Phase | Status | Notes |
| --- | --- | --- |
| 0 — Project Initialization | Complete — approved by user `(ok)` | Repository, docs, agents, skills, commands, ADR-0001 accepted |
| 1 — Game Design & Architecture | Complete — awaiting `(ok)` | GDD, world design, architecture, data/save schemas, UI/art/audio/test plans, acceptance criteria, ADR-0002–0007, review evidence in `docs/PHASE_1_REPORT.md` |
| 2 — Core Foundation | Not started | Requires Phase 1 `(ok)` and Godot install/verification; plan in `docs/PHASE_2_PLAN.md` |
| 3 — World Systems | Not started | — |
| 4 — Gameplay Systems | Not started | — |
| 5 — World Content | Not started | — |
| 6 — UI and Presentation | Not started | — |
| 7 — Quality Assurance | Not started | — |
| 8 — Platform Support | Not started | — |
| 9 — Release Preparation | Not started | — |

## What exists now (verified)

- Local independent git repository at `/data/user/0/ai.antigem/files/home/projects/TerrariaLike-GameStudio`.
- Public GitHub repository: `https://github.com/perpeppeper2-ctrl/TerrariaLike-GameStudio` (created and verified 2026-12-16; MIT; default branch `main`).
- Root docs/config: `README.md`, `AGENTS.md`, `LICENSE` (MIT), `CONTRIBUTING.md`, `CHANGELOG.md`, `DEVELOPMENT_STATUS.md`, `.gitignore`, `.gitattributes`, `.editorconfig`.
- Phase 1 design/architecture documentation (all **planned, not implemented**):
  - `docs/GDD.md` — 1.0 scope, gameplay, content minimums, backlog boundary.
  - `docs/WORLD_DESIGN.md` — deterministic generation, biomes/depths, structures, spawning, validation checklist.
  - `docs/ARCHITECTURE.md` — Godot project layout, module ownership, 5 autoloads, interfaces, performance/test seams.
  - `docs/DATA_SCHEMAS.md` — typed `.tres` content definitions, stable IDs, reference/range/localization validation.
  - `docs/SAVE_FORMAT.md` — 4 slots, JSON manifest/state + zstd dirty chunks, checksums, atomic staging/rotation, 2 backups, recovery, migrations, bounded parsing.
  - `docs/TECHNICAL_SPEC.md` — environment baseline, platform targets, parameters, performance budgets (unmeasured), security/build requirements.
  - `docs/UI_UX_SPEC.md` — screen flow, HUD, touch/keyboard/controller intent map, settings, accessibility, English/Thai localization.
  - `docs/ART_PRODUCTION_PLAN.md` — baseline pixel specs, asset minimum lists, manifest schema, placeholder/license workflow, production order.
  - `docs/AUDIO_VFX_PLAN.md` — original audio/VFX lists, budgets, captions, phase mapping.
  - `docs/TEST_PLAN.md` — headless runner decision, unit/integration/content/perf/device test levels, fixtures, CI plan (no active CI).
  - `docs/ACCEPTANCE_CRITERIA.md` — 29 traceable 1.0 acceptance criteria (all `planned`) and explicit out-of-scope backlog.
  - `docs/ROADMAP.md`, `docs/WORKFLOW.md`, `docs/CODING_STANDARDS.md`, `docs/ART_BIBLE.md`, `docs/ASSET_LICENSES.md` (no assets yet), `docs/PHASE_0_REPORT.md`, `docs/PHASE_1_PLAN.md`, `docs/PHASE_2_PLAN.md`.
  - ADRs: `0001-engine-selection.md` (accepted after Phase 0 `(ok)`), `0002-language-and-runtime.md`, `0003-content-data-format.md`, `0004-save-format-and-recovery.md`, `0005-input-abstraction.md`, `0006-release-scope-and-multiplayer.md`, `0007-test-tooling.md` (all proposed pending Phase 1 `(ok)`).
- OpenCode V2 definitions: 13 agents in `.opencode/agents/`, 2 skills (`.opencode/skills/`), 2 commands (`.opencode/commands/`).
- Placeholder structure: `game/README.md`, `tests/README.md`, `tools/README.md`, `.github/ISSUE_TEMPLATE/*`, `.github/pull_request_template.md`, `.github/workflows/README.md` (no fake CI).

## What does not exist yet

- No Godot project, game code, runtime scripts, scenes, resources, tests, builds, CI workflow, or production/placeholder art/audio assets.
- Godot and Unity are not installed in the environment; no engine smoke test has run.
- Nothing has been tested on Android or PC devices.
- The 136-boss roster, multiplayer, automation, vehicles, space, and other long-term features are backlog only; none are designed/implemented beyond the 1.0 boundary.

## Verified environment (2026-12-16, from Phase 0)

- Host: Android 16 userspace, aarch64 (arm64-v8a), Linux 6.1 kernel, 8 CPU cores, ~11 GiB RAM, ~165 GiB free.
- Tools: Git 2.56.1, GitHub CLI 2.106.1, OpenCode 2.5.1, Node 26.14.0, npm 12.2.3, pnpm 12.29.0, Python 3.14.10, OpenJDK 21, `proot-distro` (no rootfs installed).
- GitHub: authenticated as `perpeppeper2-ctrl`; token scopes include `repo`, `workflow`, `gist`, `read:org`; token value never stored in repo.
- Engine candidates: none installed. Godot `4.8-stable` release assets were checked on GitHub (Linux arm64 editor, Android export templates present); not downloaded/installed/verified.

## Verification status

- Automated game tests: **none** (no runtime code exists). No test suite is claimed.
- Phase 0 documentation/integrity checks: run and recorded in `docs/PHASE_0_REPORT.md`.
- Phase 1 documentation/integrity checks and independent review: recorded in `docs/PHASE_1_REPORT.md` (links, file/ADR presence, hygiene/secret scan, no runtime/CI files, cross-document consistency).
- Engine smoke test: not run (engine absent).
- Device/performance tests: not run (no build).

## Resolved at Phase 1 (proposed pending gate approval)

- 1.0 scope defined: offline single-player for PC + Android; Survival Adventure + Creative; finite seeded worlds; 5 biomes; 20 regular enemies; 5 bosses; 6 NPCs; full crafting/farming/fishing/cooking/alchemy/quests; English + Thai; accessibility; 4-slot robust local saves. Full long-term vision explicitly deferred.
- Multiplayer scope: deferred post-1.0 with architectural boundary (ADR-0006).
- Language/data/save/input/test decisions recorded in ADR-0002–0007.
- Content counts/IDs, schemas, validation rules, save format, UI/controls, art/audio needs, performance budgets, test plan, and 29 acceptance criteria documented.
- Engine: Godot `4.8-stable` + typed GDScript accepted after Phase 0; installation/runtime verification still pending in Phase 2.

## Blockers / risks

1. **Phase gate:** Phase 2 cannot begin until the user replies `(ok)` after reviewing the Phase 1 report.
2. **Engine runtime:** Godot has not been installed or run in this Android-based aarch64 environment. Official Linux arm64 artifacts exist, but runtime compatibility and Android export toolchain must be verified in Phase 2/8. Fallbacks: proot Ubuntu rootfs (not installed) or Android editor APK (not tested).
3. **Android export toolchain:** SDK/JDK/export templates and signing pipeline are unverified until Phase 8 (or earlier smoke check).
4. **Performance budgets:** all FPS/memory/load targets are unmeasured goals; no hardware claim is made until Phase 7/8 profiling.
5. **Content scope:** the 1.0 minimums are substantial (20 enemies, 5 bosses, 6 NPCs, ≥50 recipes, many assets/tests); Phase 4–6 must hold scope or request an approved change. No unimplemented boss/content counts as shipped.
6. **Asset production/licensing:** no art/audio/font has been selected or created; font Thai/Latin coverage and asset provenance/licensing remain future gates.
7. **Pre-release saves:** save compatibility across pre-release milestones is not guaranteed; migration policy is fixture-tested from Phase 3 and mandatory from 1.0 onward.

## Next step

On user `(ok)`: begin Phase 2 (`docs/PHASE_2_PLAN.md`) — verify/install Godot in this environment, initialize the Godot project, build the first movement/collision test map and headless test command, record baseline results, review, and stop for the next `(ok)`.
