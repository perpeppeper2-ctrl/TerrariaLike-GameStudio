# Engineering Workflow

## 1. Ten-step task workflow

Every development task follows these steps (docs-only tasks apply the relevant subset and state what was skipped):

1. **Discovery** — inspect the repo, relevant docs, code, callers, tests, fixtures, config, and existing patterns.
2. **Requirements** — define the problem, expected behavior, acceptance criteria, edge cases, and out-of-scope items.
3. **Architecture** — identify affected modules, interfaces, data changes, risks, and compatibility concerns.
4. **Planning** — split into small tasks, dependencies, owner agents, and required tests.
5. **Implementation** — smallest complete change following `docs/CODING_STANDARDS.md`; no unrelated features.
6. **Testing** — run relevant automated checks, verify edge cases, inspect warnings; report exact commands/results.
7. **Code review** — independent senior review checks correctness, architecture, maintainability, performance, security, error handling, docs.
8. **Refactoring** — fix review findings and re-run checks before completion.
9. **Documentation** — update status, changelog, architecture/decision records, and usage docs as applicable.
10. **Approval** — task is complete only when acceptance criteria and required tests pass; phase completion waits for `(ok)`.

## 2. Phase gate process

At the end of a phase the Lead Agent produces a gate report containing:

- Phase status and whether every exit criterion in `docs/ROADMAP.md` is met.
- Files created/modified.
- Checks/tests executed and their actual results.
- Known failures, risks, and things not done/not checked.
- Proposed next-phase plan (not started).

Then `DEVELOPMENT_STATUS.md` and `CHANGELOG.md` are updated and work **stops** until the user replies `(ok)`. Do not start the next phase in the same turn. If the user does not approve, record the feedback and revise the current phase.

## 3. Agent activation

- The Lead coordinates: decides which specialist agents are needed, assigns non-overlapping files/modules, and resolves conflicts.
- Activate only the roles needed for the task (for example: Game Designer + World Designer for biome definitions; Gameplay + World Systems for mining; QA + Reviewer for verification).
- Do not run every agent for every task and do not duplicate reviews.
- Specialists report changed files, tests, failures, and open issues. Reviewers and QA verify independently.
- All agents read `AGENTS.md` and follow the same standards.

## 4. Review policy

The Senior Code Reviewer:

- Reads the surrounding code, not just the diff.
- Checks correctness, edge cases, regressions, architecture boundaries, performance, security, error handling, data-loss risk, docs, and test quality.
- Reports findings by severity (blocker / major / minor / nit) with `file:line` and plain-English impact.
- Gives an explicit approve or reject recommendation. Reviewers do not edit files.
- Rejects incomplete, untested, or dishonestly documented work.

Major features require review before merge. Fixes are re-checked.

## 5. Branches, commits, and pull requests

- `main` is the protected release line; develop on feature/fix/docs branches.
- Conventional Commit messages; keep each commit focused.
- Review diffs before committing. Run relevant checks before merging.
- Major features use pull requests. Never force-push `main` without explicit authorization.
- Never commit secrets, signing keys, tokens, credentials, generated build artifacts, or private user data.
- Before any remote operation, verify GitHub authentication and repository permissions. Never claim a remote repo/release exists without confirming via GitHub.

## 6. Testing and evidence

- Tests must be actually executed. Record command, result, and any environment limitation.
- If a check cannot run (engine not installed, no device), say exactly that and mark the task incomplete/blocked as appropriate.
- New non-trivial logic needs a small test or assert-based self-check. Bug fixes need regression coverage where practical.
- Performance claims require measured profiling data with device/scene/settings recorded.

## 7. Documentation and status

- `DEVELOPMENT_STATUS.md` is the source of truth for current phase, completed work, and blockers.
- Update relevant docs in the same change that alters behavior, architecture, or scope.
- Planned features must never be written as implemented. Link implemented claims to code and tests.
- Significant technical decisions go in `docs/decisions/NNNN-title.md`.

## 8. Approval rules

Ask the user before:

- Destructive/irreversible operations: deleting user data/repos, force-push, history rewrite, mass deletion.
- Major architecture changes: engine change, language change, license change, save-format break, multiplayer architecture, flat module collapse.
- Scope changes that skip a phase or change 1.0 commitments.
- Publishing releases or making repository visibility changes.

## 9. Resource discipline

- Keep task contexts focused. Load only relevant docs and files.
- Reuse existing docs/helpers; avoid duplicate reviews and unnecessary agents.
- Summarize work between phases; maintain status and changelog continuously.
- Prefer small, verifiable increments over generating large speculative systems.
