# Phase 1 Implementation Plan — Game Design & Architecture

**Status:** Complete — approved by user `(ok)` at the Phase 1 gate (2026-12-16); results and evidence in `docs/PHASE_1_REPORT.md`. Phase 1 produced design/architecture documentation and decisions only — no runtime game code. Phase 2 plan: `docs/PHASE_2_PLAN.md`.

## Objectives

Turn the Phase 0 baseline into an approved, buildable blueprint: a scoped vertical slice, finalized GDD, module/interfaces/data/save specs, measurable acceptance criteria, and resolved or explicitly deferred decisions.

## Tasks

| ID | Task | Owner | Depends on | Deliverable / acceptance |
| --- | --- | --- | --- | --- |
| P1-01 | Confirm Phase 0 gate and scope inputs with user | Game Director | Phase 0 `(ok)` | Recorded approvals and open-question answers |
| P1-02 | Define vertical-slice scope and 1.0 boundaries | Game Director + Game Designer + Technical Architect | P1-01 | Approved scope section in GDD/ROADMAP: included systems, deferred systems, measurable "done" definition |
| P1-03 | Finalize core gameplay design | Game Designer | P1-02 | GDD sections: core loop, survival pressures, movement/combat feel, death/respawn, inventory/hotbar, crafting stations, equipment/progression, first enemies and boss/elite plan |
| P1-04 | World design specification | World Designer | P1-02 | Deterministic world pipeline, initial biome/cave/ore tables, structure/secret rules, day/night/weather scope for first release; boss roster sequencing approach (target 136 documented as backlog/roadmap, not all in 1.0) |
| P1-05 | Module architecture and interface contracts | Technical Architect + specialist programmers | P1-02, P1-03, P1-04 | Module boundaries, ownership of data, communication APIs/signals, autoload list, folder layout for `game/` and `tests/` |
| P1-06 | Data schemas and validation rules | Technical Architect + Inventory/World programmers | P1-05 | Definitions for tile, item, recipe, entity/enemy, biome, loot, quest; stable ID rules; validation expectations |
| P1-07 | Save system specification | World Systems Programmer + Technical Architect | P1-05 | Save schema v1, dirty-chunk format, checksum/backup/rotation, migration policy, Android backgrounding behavior, fixture/test plan |
| P1-08 | Performance budgets and platform profile | Technical Architect + QA Engineer | P1-02 | Measurable targets/budgets: frame, memory, chunk streaming, entity counts, load/save times, Android tiers; profiling plan |
| P1-09 | Input, UI/UX, accessibility, localization spec | UI/UX Designer + Game Designer | P1-02, P1-03 | Screen flow, touch layout principles, input intent map, settings/accessibility requirements, Thai/English text plan, font requirements |
| P1-10 | Art production plan and asset manifest | Pixel Artist + UI/UX Designer + Game Designer | P1-02, P1-04 | Required art list with frame sizes/pivots/animations, UI icon list, placeholder policy, license tracking workflow; no fake asset claims |
| P1-11 | Audio/VFX direction and scope | Game Designer + UI/UX Designer | P1-02 | Audio/VFX needs per biome/action, mobile budget notes, placeholder policy |
| P1-12 | Multiplayer decision paper | Technical Architect + Game Director | P1-02 | Decision: 1.0 offline-only vs online scope; if online, architecture/security/anti-cheat/transport plan and test strategy; if deferred, documented boundary and revisit trigger |
| P1-13 | Test strategy and CI plan | QA Engineer + Build & Release Engineer | P1-05, P1-07, P1-08 | Test levels, tool/framework decision (prefer headless Godot scripts first), fixture strategy, CI jobs/build commands to add once project exists |
| P1-14 | Roadmap acceptance criteria and requirement traceability | Game Director + QA Engineer | P1-02..P1-13 | Every 1.0 requirement mapped to design section, module, test/acceptance check, and phase; gaps visible |
| P1-15 | ADRs for decisions | Technical Architect | P1-02..P1-13 | ADRs: engine confirmation, GDScript, data format, save format, input abstraction, multiplayer scope, test tooling |
| P1-16 | Independent review and gate report | Senior Code Reviewer + QA Engineer | P1-03..P1-15 | Findings resolved; Phase 1 report with files, checks, open risks; update status/changelog; stop and request `(ok)` |

## Proposed ADR set for Phase 1

- `0002-language-and-runtime` — typed GDScript, Godot non-mono.
- `0003-content-data-format` — `.tres` resources vs JSON, stable IDs, validation.
- `0004-save-format-and-recovery` — schema/versioning/atomicity/backups.
- `0005-input-abstraction` — intents for touch/keyboard/controller.
- `0006-release-scope-and-multiplayer` — 1.0 scope, online decision.
- `0007-test-tooling` — engine-native headless GDScript test runner.

## Phase 1 verification

- Cross-document consistency check (links, terms, IDs, phase references, target numbers).
- Requirement traceability review: every 1.0 claim has acceptance criteria; deferred features clearly labeled.
- Independent reviewer pass with findings resolved.
- No runtime code, no fake test claims; only doc/link/frontmatter checks actually run are reported.

## Phase 1 gate

Phase 1 is complete when the design/architecture set is internally consistent, key decisions are approved or explicitly deferred, the vertical slice is scoped, and the gate report is presented. Work then stops until the user replies `(ok)` before Phase 2.
