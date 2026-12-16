# CI Workflows — Placeholder

No CI workflow is active yet. A workflow will be added when a real, deterministic check command exists (Phase 2+), starting with the Godot headless test command once engine installation is verified. Adding a workflow that cannot actually run the project would be misleading.

Planned jobs (see `docs/TEST_PLAN.md` and `docs/PHASE_2_PLAN.md`):

- Documentation/definition validation (links, content IDs, frontmatter, license/manifest checks).
- Content validation and headless Godot test suite with pinned Godot `4.8-stable`.
- Export smoke builds for PC and Android only when export configs and SDK/templates are verified (Phases 8+).
