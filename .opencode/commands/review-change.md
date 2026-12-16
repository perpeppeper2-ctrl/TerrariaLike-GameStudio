---
description: Independent read-only review of current changes
agent: senior-code-reviewer
subagent: true
---

Review the current changes for: $ARGUMENTS

Read the actual surrounding code and related docs/tests, not only the diff. Check correctness, edge cases, architecture boundaries, performance, security, error handling, data-loss risk, accessibility, documentation honesty, and test quality. Run read-only checks or tests when useful. Report findings in severity order with `file:line` references and plain-English impact, list checks run/results, and give an explicit approve or reject recommendation. Do not modify files.
