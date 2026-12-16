---
description: Audit current phase exit criteria and produce a gate report
agent: technical-architect
subagent: true
---

Audit the phase gate for: $ARGUMENTS

Use the `phase-gate` skill. Check `docs/ROADMAP.md`, `DEVELOPMENT_STATUS.md`, `docs/WORKFLOW.md`, and actual repository evidence. Verify each exit criterion, list files changed, checks actually run/results, blockers/risks, and what was not done/checked. If criteria are unmet, state exactly what must be fixed and who owns it. Do not start the next phase. Do not modify files.
