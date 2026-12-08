---
name: agent-browser
description: >-
  Fast Rust browser automation CLI for AI agents using Chrome/Chromium over CDP
  with accessibility-tree snapshots and compact @eN element refs. Use when the
  user needs to open or inspect websites, read on-screen data, fill forms, click
  buttons, take screenshots (full-page or annotated), extract structured web
  data, test web apps, inspect Electron apps, or connect to an already-open
  Chrome session via CDP.
---

# agent-browser

Fast native Rust browser automation CLI for AI agents. Drives Chrome/Chromium via CDP (or Firefox via WebDriver BiDi) using accessibility-tree snapshots with compact `@eN` element references.

## Start Here

This file is a compact discovery stub. Before running `agent-browser` commands, load the version-matched usage guide directly from the installed CLI:

```bash
agent-browser skills get core
```

Load individual references on demand with `agent-browser skills get core --ref <ref>` (or `--full` only when every reference is needed at once).

## Multi-Agent Session Hygiene

Always isolate work in a named session so parallel agents never hijack the shared default browser:

```bash
SESSION="$(agent-browser session id --scope worktree --prefix task)"
agent-browser --session "$SESSION" open https://example.com
agent-browser --session "$SESSION" snapshot -i
```

When attaching to the user's already-authenticated Chrome instance (`google-chrome-stable --remote-debugging-port=9222`), add `--pin-tab` so this session keeps its own tab:

```bash
agent-browser --cdp 9222 --pin-tab --session "$SESSION" open https://example.com
```

Close your isolated session when done (`agent-browser --session "$SESSION" close`).

## Specialized Built-in Skills

Run `agent-browser skills list` to inspect all CLI-bundled skills, including:

```bash
agent-browser skills get dogfood       # Exploratory QA / bug hunts with repro evidence
agent-browser skills get electron      # Electron desktop apps (VS Code, Slack, Figma, ...)
agent-browser skills get derive-client # Record HAR and derive a standalone API client
agent-browser skills get slack         # Slack workspace automation
```

## Diagnostics

If a command fails unexpectedly or a browser fails to launch, run `agent-browser doctor` first.
