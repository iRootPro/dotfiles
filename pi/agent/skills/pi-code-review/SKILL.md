---
name: pi-code-review
description: "Review a git diff from a fixed point on two independent axes: repository standards and originating specification. Invoke explicitly with /skill:pi-code-review <base-ref>."
disable-model-invocation: true
metadata:
  source: https://github.com/mattpocock/skills (MIT), adapted for Pi
---

# Two-axis code review for Pi

Use this after implementation or for a requested branch/PR review. This skill is review-only: do not edit source files unless the user separately asks for fixes.

## 1. Pin scope

- Require a base ref. If absent, ask for it; never silently use `main`.
- Verify it resolves with `git rev-parse <base-ref>`.
- Inspect `git status --short`, commits (`git log <base-ref>..HEAD --oneline`) and the merge-base diff (`git diff <base-ref>...HEAD`).
- Stop early if the diff is empty or the ref is invalid.

## 2. Gather evidence

Read applicable project instructions (`AGENTS.md`, `CONTRIBUTING.md`, coding standards), tests, and the originating spec/issue. Find the spec in this order: explicit user path/link, issue references in commits, matching files in `docs/`, `specs/` or `.scratch/`. If none exists, mark the specification axis unavailable; do not invent one.

## 3. Run independent Pi reviewers

Use `subagent({action:"list"})` first and launch available fresh-context reviewer agents in parallel. Give both reviewers the base ref, diff command, commits, relevant files and a strict read-only boundary.

- **Standards reviewer:** compare the diff to documented repository rules. Also flag only concrete judgement-call smells: unclear names, duplication, feature envy, data clumps, primitive obsession, repeated conditionals, shotgun surgery, divergent change, speculative generality, message chains, middle men, and poor inheritance. Repository rules override these heuristics.
- **Specification reviewer:** compare the diff strictly against the supplied spec. Identify missing/partial requirements, scope creep, and implementation that appears inconsistent with an explicit requirement. Quote the relevant requirement.

For a security-sensitive change, use an additional fresh reviewer focused on secrets, privilege boundaries and unsafe defaults.

## 4. Report without mixing axes

Return two headings:

## Standards

Findings grouped by severity with `file:line`, supporting evidence, and the smallest safe remediation. Separate documented-rule violations from heuristic suggestions.

## Specification

Findings with the exact requirement/source, `file:line` evidence, and the missing/wrong/extra behavior. If no spec was available, say so plainly.

Finish with finding counts and the most serious item in each axis. Do not rewrite code, conflate axes, or claim a test was run unless it actually was.
