---
name: Phase Gate
description: Use when closing a development phase, checking whether a phase is complete, or preparing the report that asks the user for (ok) before the next phase.
---

# Phase Gate

Use this skill at the boundary between development phases (see `docs/ROADMAP.md` and `docs/WORKFLOW.md`).

## Checklist

1. Read `DEVELOPMENT_STATUS.md`, the current phase section in `docs/ROADMAP.md`, and the relevant requirement/acceptance criteria.
2. For every exit criterion, verify concrete evidence: file exists, test actually ran and passed, or build/profile result recorded. Mark unimplemented/untested criteria as **not met** — never assume.
3. Confirm changed files are limited to the phase and unrelated files were not modified.
4. Run the available verification checks for this phase (for docs-only phases: link/path checks, frontmatter checks, status consistency; for code phases: real test/build commands). Record exact commands and results.
5. Confirm `DEVELOPMENT_STATUS.md` and `CHANGELOG.md` match actual state and label all plans as planned.
6. List blockers, unresolved risks, and what was intentionally not done or not checked.
7. Write the gate report in the required completion-report format from `AGENTS.md` and include a Phase 1+/next-phase plan summary if asked.
8. **Stop.** Ask for the user's `(ok)` and do not start the next phase, even if it seems obvious.

## Honesty rules

- No playable build/test/asset claims without evidence.
- If an environment limitation prevents verification (engine missing, no device), report it as a blocker/limitation instead of guessing.
- Do not mark a phase complete if a mandatory exit criterion fails; return it to the responsible role with findings.
