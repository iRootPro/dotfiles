---
name: pi-research
description: Research a technical question using primary sources and create an evidence-backed Markdown brief when requested. Invoke explicitly with /skill:pi-research <question>.
disable-model-invocation: true
metadata:
  source: https://github.com/mattpocock/skills (MIT), adapted for Pi
---

# Evidence-backed research for Pi

Use for technical decisions, library/API behavior, standards, security posture, or a project-specific research brief. Do not use it for a quick fact that can be verified directly.

## Scope

1. Restate the question, required decision, constraints, freshness requirements and target audience.
2. Inspect local context first: `AGENTS.md`, relevant source/config/docs, existing decision records and project conventions.
3. Prefer primary evidence: official documentation, specifications, maintainer announcements, source code and release notes. Use secondary sources only for orientation and label them as such.
4. For questions involving a local codebase plus external technology, use `pi-subagents` when helpful: a fresh `scout` maps local implications while a fresh `researcher` collects external primary evidence. Keep both read-only.

## Evidence and output

- Separate verified facts, interpretation, and open questions.
- Cite every material externally-derived claim with a direct URL; include exact source paths/lines or versions when available.
- State version/date assumptions and confidence. Never launder uncertain information into a recommendation.
- Do not expose secrets or copy private config into the brief.

By default, present the findings in chat. Write a Markdown artifact only if the user requests it or the research will inform a lasting project decision. Put it in the repository's existing research/decision-doc location; if none exists, propose a path before writing.

## Recommendation format

End with: recommended option, alternatives rejected and why, project impact, verification steps, risks, and the smallest next action. Research does not itself change code or infrastructure.
