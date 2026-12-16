---
name: Feature Delivery
description: Use when implementing or fixing any feature in this project after the relevant phase is approved — guides discovery, smallest complete change, tests, review, docs, and reporting.
---

# Feature Delivery

Follow `AGENTS.md`, `docs/WORKFLOW.md`, `docs/ARCHITECTURE.md`, and `docs/CODING_STANDARDS.md`.

## 1. Discover before writing

- Read the relevant docs and source files, including callers, tests, fixtures, config, exports, and data definitions the change reaches.
- Check what already exists: engine features, existing helpers/components/services/patterns. Reuse before inventing.
- List affected modules and users: what could break, what data could be lost/exposed, what callers stop working. That is the scope; keep everything else out.

## 2. Pick the smallest complete change

Use this order: not needed? → already in codebase? → standard library/engine feature? → installed dependency? → one clear line? → smallest working code. No speculative abstraction, options, config, or "for later" code. Keep the surrounding structure and naming. Never cut validation, error handling, security, accessibility, or data-loss protection.

## 3. Implement and test

- Make focused changes in your owned module only; coordinate cross-module interface changes with the Lead.
- Add a small automated test or assert-based self-check for non-trivial new logic (branches, loops, parsers, money/inventory/security/save logic) and regression coverage for bug fixes where practical.
- Use a `shortcut: <limit>, <when to upgrade>` comment for any known shortcut.
- Run the tests and inspect errors/warnings. If they cannot run, say why and do not claim success.

## 4. Review and report

- Run relevant checks; update docs/CHANGELOG/status when behavior or architecture changes.
- Request independent review via `/review-change` for major work; fix findings and re-run checks.
- Report files changed, exact checks run/results, failures, unresolved risks, and what was not done/checked. If this closes a phase, stop and wait for `(ok)`.
