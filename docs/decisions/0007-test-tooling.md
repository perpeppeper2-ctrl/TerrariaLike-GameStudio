# ADR-0007: Test Tooling — Engine-Native Headless GDScript Runner

- **Status:** Accepted — approved by user `(ok)` at the Phase 1 gate (2026-12-16)
- **Date:** 2026-12-16
- **Decision owner:** QA Engineer + Technical Architect
- **Related:** `docs/TEST_PLAN.md`, `docs/TECHNICAL_SPEC.md`, `docs/CODING_STANDARDS.md`

## Context

Tests must run headlessly in this environment/CI, cover pure logic and headless scene integration, and avoid unnecessary dependencies. Options: a third-party Godot test addon (e.g., GUT/WAT), a custom minimal GDScript runner under `tests/`, or external-language tests (Python/pytest) against exported data. No test infrastructure exists yet; Godot is not installed in the current environment.

## Options considered

### Engine-native headless GDScript runner (chosen)

- Small repository-owned runner script (suite discovery/registration, assertions, summary, non-zero exit) executed by Godot `--headless`.
- No addon version compatibility risk with Godot 4.8, no extra install/network step, direct access to `res://` game code/classes/resources and scene tree for integration tests.
- Tests share language/types with the game; fixtures and content validator can reuse the same code.

### Third-party addon (GUT/WAT/etc.)

- Mature assertion/mocking/UI features, but adds an external dependency/version pin, more CI/install setup, and possible breakage with Godot 4.8; many features not needed for a small deterministic suite.

### External Python/pytest for salvaged logic

- Good for pure-data validation, but cannot exercise GDScript gameplay/scenes directly and would duplicate model logic; only documentation/content lint scripts use Python where appropriate.

## Decision

Use a **minimal custom headless GDScript test runner** under `tests/` with built-in assertions, deterministic fixtures, and non-zero failure exit, invoked by Godot `--headless` (exact working command confirmed in Phase 2). Add no test addon initially; documentation/content checks may use small Python/shell scripts. Tests are organized by module and level per `docs/TEST_PLAN.md` and run in CI once the command works in Phase 2.

## Consequences

- Positive: zero extra dependencies, works with pinned Godot, direct engine API access, reusable content validation, simple CI.
- Negative: we own runner features (assertions, grouping, reporting); no built-in mocking/parallelism/HTML reports (not required initially). Godot headless startup per run has some overhead.
- Mitigations: keep runner small and focused; add features only as real test needs appear; verify the exact `--script`/`--path` invocation and headless behavior in Phase 2.

## Revisit triggers

- The custom runner cannot cover a required test capability (e.g., complex scene/UI automation, parallel suites) without disproportionate code.
- Godot 4.8 headless behavior prevents running tests from the planned `tests/` layout.
