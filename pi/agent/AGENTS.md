# Global Pi workflow notes

Use these preferences in Pi sessions unless a project `AGENTS.md` says otherwise.

## Default workflow

- Execute small, safe tasks directly within the configured permissions.
- Check `git status --short` before broad edits and preserve user changes.
- For risky or ambiguous work, ask first or use `/plan`/`oracle` before editing.
- End implementation tasks with changed files, validation commands, and residual risks.

## Development in Orca

When Pi is running in an Orca-managed session, use this section instead of the
Pi subagent routing below for supervised development. Also use it when the user
explicitly requests Orca and its runtime is reachable. Routine questions and
small, safe tasks do not need a new Run. Outside Orca, keep the Pi workflow below.

- Use the session's `ORCA_CLI_COMMAND` when available. Load the installed
  `orca-cli` and `orchestration` guides via `orca skills get`; verify the host and
  `orca agent installed --json` before choosing a worker ID. Use `--environment
  local` for local launches and tracking. If `pi` is not listed, do not assume
  `worker-start --agent pi` works. Use a verified agent for automatic dispatch,
  or use a Pi terminal inside the assigned Orca worktree if the user wants Pi
  specifically. Only attach it as a supervised worker if Orca confirms the
  terminal is attachable and accepts the dispatch.
- Use one coordinating workspace and one native Run per feature, even across
  repositories. Give each concurrent writer its own named feature branch and
  Orca worktree. Prefer `new-child` from the coordinating workspace or create
  with `--parent-worktree <selector>`. Select the other repo explicitly for
  cross-repo work. Verify the parent, branch and base ref independently. Reuse an
  existing assignment; do not move, delete or reparent active worktrees without
  authorization, or implement on or merge into the default branch without it.
- Use native Tasks, `--deps` and Dispatches. Start independent tasks in parallel
  and start downstream tasks only when the required tests and review evidence
  are in. Reuse the shared `~/.config/opencode/templates/orca-task-brief.md` when
  present (under `$XDG_CONFIG_HOME` if set); otherwise include the same goal,
  scope, prerequisites, acceptance criteria, checks and report in the brief.
  A dispatched worker reports to its coordinator instead of launching another
  worker for its assignment.
- Prefer `orchestration task-list --brief`, `worker-list --json`, `gate-list`
  and `worktree ps --json` over transcript reading. Update the worktree board
  at meaningful transitions (`todo`, `in-progress`, `in-review`, `completed`
  by default), with a short comment for the task, commit, evidence or blocker.
  Keep the Run authoritative. Wait for native events rather than polling;
  require `worker_done` with the exact branch, commit, check commands, results,
  skips and blockers. An idle agent or an unread message is not completion.
- Ask a separate read-only Orca worker to review exact commits and evidence.
  Send fixes back to the writer, repeat affected checks, and re-review material
  fixes. Integrate on feature branches and verify the combined commits before
  asking the user to accept. Use decision gates for decisions that need user
  input, including production rollout. For parallel stateful checks, isolate
  test databases, Compose project names, service state and ports as applicable;
  let project-specific setup and archive clean up only their own resources.

## Subagents

The main agent owns the task, design decisions, integration, final diff, and acceptance. Delegation is optional: use it only when independent evidence, context reduction, or safe parallelism repays its token and coordination cost.

### Routing

- **Small, clear, low-risk edit:** work directly; do not launch a subagent.
- **Unfamiliar code or several subsystems:** launch one read-only `scout`, then use its concise handoff to plan the work.
- **External facts, current documentation, or multi-source comparison:** launch `researcher`; it must return source links, quoted evidence, uncertainties, and a recommendation. The main agent assesses the evidence before relying on it.
- **Bounded approved implementation:** give exactly one `worker` an explicit scope, affected paths/contracts, acceptance criteria, and validation command.
- **High-risk work** (auth, networking, data/migrations, public API, security, complex refactor, or cross-subsystem change): use `scout → worker → fresh read-only reviewer → one targeted fix pass → validation`.
- **Architecture or trade-off decision:** use read-only `oracle` only when a concrete decision needs an independent challenge; the main agent still decides.

### Boundaries and cost controls

- Keep dependent and short steps with the main agent. Parallelize only independent, clearly bounded work.
- Run at most one scout per task and one writer per source area/worktree. Never give overlapping files to concurrent writers.
- Use reviewers only for high-risk changes, an explicit review request, or when validation cannot prove correctness. Ask each reviewer for a distinct angle and evidence tied to the diff.
- Every child prompt must state: goal, scope/non-goals, relevant paths or contracts, acceptance criteria, validation, expected report, and stop/escalation conditions.
- Treat child output as evidence, not truth: inspect the diff and run relevant tests, type checks, lint, or other project validation before completion.
- Cap review/fix at one loop unless new evidence changes the plan or the user approves additional work.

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
