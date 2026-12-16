# ADR-0002: Language and Runtime — Typed GDScript on Godot Non-Mono

- **Status:** Accepted — approved by user `(ok)` at the Phase 1 gate (2026-12-16)
- **Date:** 2026-12-16
- **Decision owner:** Technical Architect
- **Related:** ADR-0001, `docs/ARCHITECTURE.md`, `docs/TECHNICAL_SPEC.md`, `docs/CODING_STANDARDS.md`

## Context

Godot `4.8-stable` is the accepted engine (ADR-0001). We need a language/runtime for a modular 2D simulation + presentation game targeting PC and Android, lightweight to build/test in the current aarch64 Android userspace environment and on CI. Candidate approaches: typed GDScript on the standard (non-mono) Godot build; C# on the .NET/Mono Godot build; GDExtension (C++/Rust/native).

## Options considered

### Typed GDScript (Godot non-mono) — chosen

- Built into every Godot build, no separate .NET SDK/runtime packaging or Android .NET export complexity.
- Closest integration with Godot scenes/resources/signals; typed GDScript supports static types, classes, lambdas, and fast iteration.
- Content `.tres` resources and tool/validation scripts can share one language and run headless.
- Sufficient for 2D simulation; performance-critical hot loops can be designed around chunk data, pooling, and intervals first.

### C# (Godot Mono)

- Stronger static typing/tooling; more familiar to C# developers.
- Extra SDK/runtime and larger exports; Android .NET export/signing adds complexity; heavier environment/CI footprint for modest gain in a 2D tile game.
- Interop with `.tres`/engine APIs is less native than GDScript.

### GDExtension / native code

- Maximum CPU control; useful only if profiling proves GDScript cannot meet budgets.
- Higher toolchain complexity, per-platform build matrices, memory-safety risk; poor fit before performance evidence exists.

## Decision

Use **typed GDScript 2.0** with Godot `4.8-stable` standard (non-mono) builds. Write gameplay/pure logic in typed GDScript with deterministic, worker-safe pure functions for generation/codecs. Do not introduce C#, GDExtension, or third-party addons without a new ADR backed by measured need.

## Consequences

- Positive: minimal toolchain, single language, fast headless validation/test scripts, smaller repo/environment footprint, simple Android export path once templates/SDK are verified.
- Negative: static typing is not as strict as C#; performance ceilings require profiling and pooling discipline; Godot editor/tooling integration must be verified in this environment (Phase 2).
- Mitigations: typed annotations where practical, pure modules, benchmarks in Phase 7, and an evidence-based escape hatch via GDExtension only if budgets fail.

## Revisit triggers

- Profiling shows a specific hot path cannot meet measured targets in GDScript after algorithmic/pooling fixes.
- A required platform or engine feature is unavailable to GDScript/non-mono Godot 4.8.
