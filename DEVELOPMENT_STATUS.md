# Development Status

**Last updated:** 2026-12-16
**Current phase:** Phase 0 — Project Initialization: **COMPLETE, awaiting user `(ok)`**
**Next phase:** Phase 1 — Game Design & Architecture: **NOT STARTED** (blocked by phase gate)
**Build status:** No playable build. No runtime code. No automated tests exist yet.

## Phase tracker

| Phase | Status | Notes |
| --- | --- | --- |
| 0 — Project Initialization | Complete — awaiting `(ok)` | Repository, docs, agents, skills, commands, ADR-0001 prepared |
| 1 — Game Design & Architecture | Not started | Plan ready in `docs/PHASE_1_PLAN.md` |
| 2 — Core Foundation | Not started | Requires Godot install/verification |
| 3 — World Systems | Not started | — |
| 4 — Gameplay Systems | Not started | — |
| 5 — World Content | Not started | — |
| 6 — UI and Presentation | Not started | — |
| 7 — Quality Assurance | Not started | — |
| 8 — Platform Support | Not started | — |
| 9 — Release Preparation | Not started | — |

## What exists now (verified)

- Local independent git repository at `/data/user/0/ai.antigem/files/home/projects/TerrariaLike-GameStudio`.
- Public GitHub repository: `https://github.com/perpeppeper2-ctrl/TerrariaLike-GameStudio` (created and verified 2026-12-16).
- Root docs: `README.md`, `AGENTS.md`, `LICENSE` (MIT), `CONTRIBUTING.md`, `CHANGELOG.md`, `DEVELOPMENT_STATUS.md`, `.gitignore`, `.gitattributes`, `.editorconfig`.
- Documentation: `docs/GDD.md`, `docs/ART_BIBLE.md`, `docs/ARCHITECTURE.md`, `docs/TECHNICAL_SPEC.md`, `docs/ROADMAP.md`, `docs/WORKFLOW.md`, `docs/CODING_STANDARDS.md`, `docs/ASSET_LICENSES.md`, `docs/PHASE_1_PLAN.md`, `docs/PHASE_0_REPORT.md`, `docs/decisions/0001-engine-selection.md`.
- OpenCode V2 definitions: 13 agents in `.opencode/agents/`, 2 skills in `.opencode/skills/`, 2 commands in `.opencode/commands/`.
- Placeholder structure: `game/README.md`, `tests/README.md`, `tools/README.md`, `.github/ISSUE_TEMPLATE/*`, `.github/pull_request_template.md`, `.github/workflows/README.md`.

## What does not exist yet

- No Godot project, game code, tests, builds, CI workflow, production art/audio assets, or playable content.
- Godot and Unity are not installed in the environment; no engine smoke test has run.
- Nothing has been tested on Android or PC devices.
- The 136-boss roster, biomes, multiplayer, automation, vehicles, etc. are design vision/backlog only; none are implemented or individually designed yet.

## Verified environment (2026-12-16)

- Host: Android 16 userspace, aarch64 (arm64-v8a), Linux 6.1 kernel, 8 CPU cores, ~11 GiB RAM, ~165 GiB free.
- Tools: Git 2.56.1, GitHub CLI 2.106.1, OpenCode 2.5.1, Node 26.14.0, npm 12.2.3, pnpm 12.29.0, Python 3.14.10, OpenJDK 21, `proot-distro` (no rootfs installed).
- GitHub: authenticated as `perpeppeper2-ctrl`; token scopes include `repo`, `workflow`, `gist`, `read:org`; token value never stored in repo.
- Engine candidates: none installed. Godot `4.8-stable` release assets checked on GitHub (Linux arm64 editor, Android export templates present); not installed/verified.

## Verification status

- Automated tests: **none** (no runtime code exists). No test suite is claimed.
- Phase 0 documentation/integrity checks: run and recorded in `docs/PHASE_0_REPORT.md`.
- Engine smoke test: not run (engine absent).
- Device/performance tests: not run (no build).

## Open decisions (for Phase 1)

- 1.0/vertical-slice scope and content targets.
- Multiplayer release scope and architecture (offline-first 1.0 vs online).
- Survival pressure model, death penalties, combat/class mechanics.
- Data format, save schema details, test tooling.
- Android hardware tiers and measured FPS/memory budgets.
- Art production pipeline/tooling and asset production order.

## Blockers / risks

1. **Phase gate:** Phase 1 cannot begin until the user replies `(ok)` after reviewing Phase 0.
2. **Engine runtime:** Godot has not been installed or run in this Android-based aarch64 environment. Official Linux arm64 artifacts exist, but runtime compatibility and Android export toolchain must be verified in Phase 2/8. Fallbacks: proot Ubuntu rootfs (not installed) or Android editor APK (not tested).
3. **Scope:** the full brief is very large; the first release must be scoped to a vertical slice in Phase 1 to avoid claiming unsupported breadth.

## Next step

On user `(ok)`: execute `docs/PHASE_1_PLAN.md` (design/architecture only), produce a Phase 1 gate report, then stop and wait for the next `(ok)`.
