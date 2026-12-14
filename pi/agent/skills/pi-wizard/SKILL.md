---
name: pi-wizard
description: Design a safe interactive Bash wizard for manual setup, credentials, third-party dashboards, migrations, or cutovers that an agent cannot perform. Invoke explicitly with /skill:pi-wizard <procedure>.
disable-model-invocation: true
metadata:
  source: https://github.com/mattpocock/skills (MIT), adapted for Pi
---

# Safe manual-procedure wizard

Create a wizard only for human-only steps: authentication, secret creation, web-console clicks, hardware actions, or a confirmed migration/cutover. Do not create one for actions Pi can safely perform itself.

## 1. Discover and scope

Read the repository instructions, setup docs, `.env.example`, CI workflows, deployment configs and existing scripts. Identify every required manual stage, produced value, destination, whether it is secret, and whether it is reversible.

Present the proposed ordered stages to the user before authoring. Do not guess third-party UI paths: verify them from current official docs or ask the user.

## 2. Author safely

Create the script under `scripts/` only for a repeatable project procedure; otherwise use a clearly temporary scratch path. It must:

- use `#!/usr/bin/env bash` and `set -euo pipefail`;
- show `Stage N/M`, intent, prerequisites and an abort option;
- open documented URLs only after clear user consent;
- read secrets with `read -r -s`, never echo or log them;
- never hardcode a secret or copy it into a committed file;
- write sensitive values to a gitignored `.env` or configured secret store only after showing the non-secret destination and asking for confirmation;
- request explicit confirmation before destructive, irreversible or billable operations;
- be idempotent where possible and print rollback/recovery instructions.

For infrastructure, do not manipulate router/service configuration without a dated backup and explicit rollback step. Never print raw production configuration or credentials.

## 3. Validate and hand off

Run `bash -n <script>` and `shellcheck` when available. Mark executable. Statically trace that every required value is captured, stored only in its approved location, and that CI secret names match their consumers.

Do not execute a wizard end-to-end: it intentionally waits for a human and may alter remote state. Report its path, validation output, invocation command and the exact manual stages it will guide.
