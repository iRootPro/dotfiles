---
description: Browser QA for a local or remote web app
argument-hint: "<url or task>"
---
Run browser QA for: $ARGUMENTS

Use `chrome-dev-tools` for interactive inspection by default. Use `playwright-browser` when repeatable scripted checks, screenshots, console/network capture, or auth state are useful.

Checklist:
1. Open the page and wait for load.
2. Inspect the accessibility tree before screenshots.
3. Check console-visible errors where possible.
4. Test the core user path from the prompt.
5. Capture a screenshot only for visual verification.
6. Report bugs with reproduction steps and suggested fixes.
