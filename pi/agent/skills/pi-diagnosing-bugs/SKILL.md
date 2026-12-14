---
name: pi-diagnosing-bugs
description: Run a disciplined, evidence-first diagnosis of a hard bug, failure, or performance regression. Invoke explicitly with /skill:pi-diagnosing-bugs when a quick fix would be guesswork.
disable-model-invocation: true
metadata:
  source: https://github.com/mattpocock/skills (MIT), adapted for Pi
---

# Evidence-first bug diagnosis

Use this only for a non-trivial failure or regression. For a small, obvious fix, keep Pi's normal direct workflow.

## Safety first

- Read the project's `AGENTS.md`, `CONTEXT.md`, ADRs and relevant runbooks.
- Preserve user changes; inspect `git status --short` before edits.
- Treat credentials, tokens, private hostnames, URLs and raw service configs as secrets. Redact saved output and keep secrets in environment variables.
- For infrastructure, make a dated backup before mutation and capture the diagnostic state *before* restarting a service.

## 1. Create a feedback loop before theorising

Build and run one unattended command that exercises the user's exact symptom and can produce a clear pass/fail result. Prefer, in order:

1. a failing focused test;
2. a curl/CLI check against the real service;
3. a deterministic fixture or snapshot;
4. browser automation;
5. replay of a redacted trace;
6. a minimal throwaway harness;
7. a differential or `git bisect run` check.

The loop must be specific, deterministic or high-reproduction-rate, fast enough to run repeatedly, and safe to run unattended. State the exact command and its redacted output. Do not inspect code for a root-cause theory until this exists.

If no loop can be built, stop and report what was tried. Request the smallest missing artifact or access: a redacted log/trace, reproduction steps, or permission for temporary instrumentation.

## 2. Reproduce and minimise

Run the loop repeatedly. Confirm it hits the reported symptom, then remove inputs/config/callers one at a time until every remaining part is load-bearing. Save only redacted, minimal artifacts.

## 3. Rank hypotheses

Give 3–5 falsifiable hypotheses, each with a prediction in this form:

> If **X** is the cause, changing or observing **Y** will make **Z** happen.

For consequential or ambiguous work, present these to the user before testing. Otherwise state the ranking and proceed one probe at a time.

## 4. Instrument narrowly

Choose the smallest probe that distinguishes the top hypotheses: debugger/REPL first, then a targeted tagged log (`[DEBUG-<short-id>]`), then a measurement or profiler for performance. Change one variable at a time. Do not dump all logs or restart services merely to see whether the symptom disappears.

## 5. Fix and lock it down

Turn the minimised repro into a regression test or durable verification command at the correct integration seam. Make it fail, apply the smallest fix, make it pass, and rerun the original loop.

## 6. Clean up and report

Remove temporary diagnostics/harnesses, verify no tagged logs remain, and report:

- cause and supporting evidence;
- changed files/configuration and backup/rollback location;
- exact validation commands and results;
- residual uncertainty or monitoring needed.
