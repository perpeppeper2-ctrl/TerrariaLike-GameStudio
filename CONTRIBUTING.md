# Contributing

Contributions are welcome once the relevant phase is approved. The project is developed phase by phase; do not open a pull request that jumps ahead of the phase gate or mixes unrelated systems.

## Before you start

1. Read `AGENTS.md`, `DEVELOPMENT_STATUS.md`, and `docs/WORKFLOW.md`.
2. Read the design and architecture sections relevant to your change.
3. Check open issues and avoid duplicating work.

## Branches and commits

- Branch from `main`: `feat/<short-topic>`, `fix/<short-topic>`, `docs/<short-topic>`, or `chore/<short-topic>`.
- Use Conventional Commits, for example `feat(world): add deterministic terrain seed`.
- Keep commits focused. Do not commit generated builds, local editor state, secrets, or signing material.
- Never force-push `main` without explicit maintainer approval.

## Pull requests

- Describe what changed, why, affected modules, and tests run.
- Link the relevant phase/task and acceptance criteria.
- UI or visual changes need screenshots or short recordings if practical.
- New assets must be original or license-compatible and added to `docs/ASSET_LICENSES.md` with proof.
- Major features need review by `senior-code-reviewer` and passing checks before merge.

## Tests

Run the checks relevant to your change and report the exact commands and results. If tests cannot run in your environment, say so plainly. Do not mark work complete with unexplained failures.

## Reporting bugs and security issues

- Use the GitHub issue templates for normal bugs and feature requests.
- Do not post secrets, personal data, or exploit details in a public issue. Report security-sensitive matters privately to the repository maintainers first.

## License

By contributing original code or documentation, you agree it is released under the repository's MIT License. Third-party material must keep its own license and be documented in `docs/ASSET_LICENSES.md`.
