---
description: Review current git diff with focused subagent reviewers
argument-hint: "[focus]"
---
Review the current git diff. Focus: ${ARGUMENTS:-correctness, tests, simplicity, security, and accidental unrelated changes}.

Use this pattern when helpful:
- run parallel `reviewer` subagents with distinct angles: correctness, tests/coverage, and unnecessary complexity;
- synthesize only actionable findings;
- do not edit unless I explicitly ask for autofix.

Return:
- blocking issues;
- recommended improvements;
- what looks good;
- exact files/lines when possible.
