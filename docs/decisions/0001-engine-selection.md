# ADR-0001: Game Engine Selection — Godot 4

- **Status:** Accepted — Phase 0 approved by user `(ok)` on 2026-12-16; engine installation and version pin verified in Phase 2
- **Date:** 2026-12-16
- **Decision owner:** Technical Architect (recommendation), Game Director; approved by user `(ok)` after Phase 0
- **Related:** `docs/TECHNICAL_SPEC.md`, `docs/ARCHITECTURE.md`, `docs/ROADMAP.md`

## Context

We need an engine for an original 2D pixel-art sandbox survival/RPG targeting PC and Android, with modular architecture, strong 2D tile/world tooling, good performance on modest Android hardware, an open-source-friendly license, and a build pipeline usable in this development environment. The environment is aarch64 Linux (Android 16 userspace) with Git, Java 21, Node, Python, and `proot-distro`, but **no engine is currently installed**. The only installed engine candidate evaluated is none; both Godot 4 and Unity were evaluated on requirements and available evidence.

## Options considered

### Godot 4 (4.8-stable)

- **License:** MIT, no royalties or seat fees, fully open source.
- **2D/tile support:** first-class 2D renderer, tilemap layers, scene/resource system, pixel-art friendly import; strong fit for chunked tile rendering and custom generators.
- **Platforms:** PC and Android export; official `4.8-stable` release (2026-12-10) publishes Linux arm64 editor and Android export templates/editor builds.
- **Architecture/modularity:** scenes/resources/signals and typed GDScript encourage module separation; easy headless test execution; data-driven `.tres` resources.
- **Environment fit:** small editor/runtime footprint; Linux arm64 artifacts exist; Android editor APK exists as a fallback. Runtime still needs verification in this environment (not installed).
- **Language:** typed GDScript keeps builds simple and avoids a separate .NET runtime; C# optional later if profiling ever justifies it.
- **Ecosystem:** large community, open development, free to use publicly; fewer built-in live-service/backend services than Unity (not required for offline-first core; multiplayer planned later).

### Unity

- **Strengths:** mature editor, large asset ecosystem/store, strong 2D Tilemap and C# tooling, extensive console/backend services, broad hiring/community familiarity.
- **Concerns for this project/environment:** proprietary licensing and account/subscription requirements; larger editor, project, and build footprint; Android export requires Unity Hub/editor + Android modules (heavy for the current device environment and harder to automate headlessly); licensing changes over time create release risk; overkill for a code-driven 2D tile game; .NET/C# build pipeline heavier than typed GDScript for this scope.
- **Unverified:** no Unity installation or build was attempted in this environment; evaluation is based on documented platform/tooling constraints.

### Evaluation matrix

| Criterion | Godot 4 | Unity | Notes |
| --- | --- | --- | --- |
| 2D performance & pixel-art fit | Strong | Strong | Both capable; Godot's 2D-first workflow is leaner for this project |
| PC compatibility | Strong | Strong | Both export Windows/Linux easily |
| Android compatibility | Good, needs toolchain setup | Good, needs heavyweight modules | Neither verified on device yet |
| Tilemap/chunk support | Strong native 2D tile layers; custom chunk renderer straightforward | Strong Tilemap; C# ecosystem | Godot sufficient and easier to keep data-driven |
| Modularity | Good (resources/scenes/signals; watch autoload misuse) | Good (components/ScriptableObjects) | Architecture discipline required either way |
| Community/support | Large open community | Larger commercial ecosystem | Unity wins ecosystem breadth; not decisive for offline-first core |
| Build pipeline in this environment | Lightweight, official arm64 editor artifact, headless tests | Heavy, account/licensing dependency, harder headless | Decisive for this environment |
| License/cost | MIT, free, open source | Proprietary, subscription/revenue terms | Decisive for public MIT project |
| Android packaging | Export templates + SDK/JDK | Unity modules + SDK/JDK/NDK | Both require Phase 8 verification |

## Decision

Adopt **Godot 4.x**, pinning **Godot `4.8-stable`** at installation in Phase 2, with typed **GDScript** and a modular `game/` architecture as described in `docs/ARCHITECTURE.md`.

## Consequences

- Positive: MIT-licensed toolchain and original code, simple public repo, small footprint, strong 2D pixel-art workflow, headless-friendly automated tests, clear data-driven content path.
- Negative/risks: Godot is not installed or verified in this environment yet; Linux arm64 runtime compatibility on this Android-based environment and Android export toolchain must be tested in Phase 2/8; Godot's ecosystem has fewer ready-made live-service/backend tools; multiplayer backend/networking must be designed and validated when in scope.
- Mitigations: install and smoke-test the official Linux arm64 editor (or approved fallback) early in Phase 2; record exact version; keep engine-facing code modular and data-driven; re-evaluate only via a new ADR with evidence.

## Revisit triggers

- Godot cannot run/build reliably in the target environment after reasonable setup effort.
- Performance profiling proves Godot cannot meet measured targets on supported hardware.
- A platform requirement emerges that Godot 4 cannot satisfy and Unity can, with the trade-offs documented and approved.
