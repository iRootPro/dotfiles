# Global Pi workflow notes

Use these preferences in Pi sessions unless a project `AGENTS.md` says otherwise.

## Default workflow

- Default mode is YOLO: execute small safe tasks directly.
- Check `git status --short` before broad edits and preserve user changes.
- For risky or ambiguous work, ask first or use `/plan`/`oracle` before editing.
- End implementation tasks with changed files, validation commands, and residual risks.

## Subagents

Use `pi-subagents` when extra context or independent review would improve the result:

- `scout` before planning unfamiliar code.
- `researcher` / `librarian` before trusting external facts.
- `planner` for multi-step changes.
- `worker` for approved implementation handoffs.
- `reviewer` for final diff review.
- `oracle` to challenge assumptions before risky decisions.

Preferred larger-task loop: clarify → scout/research → planner → worker → fresh reviewers → apply only useful fixes.

When `pi-intercom` is available, subagents should use supervisor contact for blocking decisions instead of guessing.

## Browser, research, and media

- Use `pi-web-access` for web search, docs, GitHub repos, PDFs, YouTube, and local video understanding.
- Use `chrome-dev-tools` first for interactive browser inspection; use `playwright-browser` for repeatable browser QA.
- Use `frontend-design` for UI implementation or redesign requests.
- Use `imagegen` only for explicit raster image generation/editing requests.

## Personal workflows

- Use `obsidian-llm-wiki` for knowledge-base and Obsidian work.
- Use `telegram-post-writer` for Telegram drafts and posts.
- Use `reels-builder`, `shorts-footage-review`, and `video-publisher` for video workflows.
- Use `habit-monthly-report` only when the user explicitly asks for habit stats/reporting.
