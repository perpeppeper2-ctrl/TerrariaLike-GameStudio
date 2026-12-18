# Phase 7 Implementation Plan — Quality Assurance

**Status:** COMPLETE (headless-verifiable scope) — independent review `APPROVE`, pending user gate `(ok)` (2026-12-19). Tasks P7-01…P7-07 map to `docs/ROADMAP.md` §Phase 7, `docs/TEST_PLAN.md` §3.5 and §6, and `docs/ACCEPTANCE_CRITERIA.md`.

## Objectives

Expand automated regression/integration/soak verification, close clear headless-verifiable gameplay bugs uncovered during QA passes, measure headless logic performance across B1–B8 (`docs/TEST_PLAN.md` §3.5) including before/after profiling, validate requirement-to-test traceability, and document all remaining known issues and unverified platform/display/thermal/battery checks honestly.

## Tasks

| ID | Task | Owner(s) | Depends on | Deliverable / acceptance |
| --- | --- | --- | --- | --- |
| P7-01 | Targeted bug fixes from QA pass | Gameplay + World Systems | Phase 6 `(ok)` | Wall mining/placement + tool/tier/unbreakable/drop/creative gating (`InteractionService`); one-way platform drop-through + swimming + creative flight (`PlayerMotor`, `InputRouter`, `WorldState`, `ContentDB`, `MovementConfig`); respawn Weakened 60 s + status expiry (`GameSession`) |
| P7-02 | Expanded regression/integration suite | QA Engineer | P7-01 | `tests/unit/test_phase7_regression.gd` covering movement/platforms/swimming/flight, walls/lighting/station/save round-trip, hazards/death/respawn/Weakened, save recovery stress matrix, and daily loop (time/weather/dawn/NPC/fishing/trade); full suite green |
| P7-03 | Profiling & optimization | World Systems + QA | P7-01 | Before/after wall→item lookup caching in `InteractionService` (measured in `tools/benchmark_phase7.gd`); verify no regression in edit latency |
| P7-04 | Headless benchmarks B1–B6, B8 | QA Engineer | P7-01…P7-03 | `tools/benchmark_phase7.gd` producing measured headless logic timings, memory deltas, device/build details, and explicit headless-only caveats |
| P7-05 | Long-session soak test (B7) | QA Engineer | P7-01…P7-03 | `tools/soak_phase7.gd` simulating 60 minutes at 60 Hz (216,000 ticks) with streaming, edits, liquid, dawn fan-out, combat, periodic staged save/load (12 checkpoints), memory/node/orphan tracking |
| P7-06 | Acceptance traceability validator & status audit | QA + Lead | P7-02…P7-05 | `tools/validate_traceability.py` validating `docs/ACCEPTANCE_CRITERIA.md` AC-01..AC-29 structure, statuses, and evidence refs; truthful status updates preserving `planned`/`in progress` where Phase 8/9 or live-world evidence is outstanding |
| P7-07 | Documentation, review & Phase 7 gate | QA + Reviewer + Lead | P7-01…P7-06 | `docs/PHASE_7_REPORT.md`, updates to `DEVELOPMENT_STATUS.md`, `CHANGELOG.md`, `README.md`, `tests/README.md`, `tools/README.md`, `docs/ROADMAP.md`; remove temp scratch scripts; independent read-only review until APPROVE; commit/push; Thai gate report asking `(ok)` |

## Explicitly out of scope for this headless environment

- Real display/GPU rendering, FPS targets, frame pacing, visual/UI scaling checks, Thai typography shaping, and audio playback/loudness.
- Physical Android thermal/battery checks, multi-touch/controller hardware, Android lifecycle background/resume save, and PC/Android exports (blocked until Phase 8 exports/device runs).
- Full live `WorldRuntime` scene wiring, `GameSession` world-chunk save/load persistence, chest persistence, creative full-palette UI, and Weakened combat stat modifier application — documented as known limitations rather than expanded into Phase 7 scope.
