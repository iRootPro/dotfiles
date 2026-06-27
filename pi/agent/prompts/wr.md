---
description: Finish the current task end-to-end with validation and review
argument-hint: "[task or constraints]"
---
Finish this task end-to-end: $ARGUMENTS

Workflow:
1. Inspect the current repo state with `git status --short` before broad edits.
2. Implement the smallest correct change.
3. Run focused validation/tests or explain why they are not available.
4. Review your own diff for regressions, secrets, and unrelated changes.
5. If the change is non-trivial, run a `reviewer` subagent on the final diff and apply only feedback that clearly improves the result.
6. End with: changed files, commands run, validation result, and residual risks.
