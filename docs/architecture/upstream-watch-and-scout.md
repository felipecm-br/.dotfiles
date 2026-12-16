# Upstream Watch & GitHub Scout

How the AI workflow keeps up with the tools it runs, the fork it carries, the competitors it is benchmarked against, and new projects on GitHub. It complements [`ai-update`](../utils.md), which installs upgrades. These tools say what changed and whether it is worth adopting.

## Design: scripts gather, agents decide

| Layer | What | Why this split |
| :--- | :--- | :--- |
| **Manifest** | `utils/.config/ai-upstream/sources.toml`: every source with its `kind` (`dependency`, `fork`, `reference`, `own`), the project it `feeds` (`waymux`, `waymaker`, `lazygitrs`, `workflow`), the `area` it can improve, its own extra `keywords`, the keywords that flag a release-note line, and the `[scout]` queries | One list both tools read; scout excludes everything already in it |
| **Gathering** | [`ai-upstream`](../../utils/.local/bin/ai-upstream) (`watch` and `scout`; `ai-scout` is a link to it): `gh api`, `git`, and a scrape of github.com/trending | Deterministic, no tokens, a few seconds; safe to run from a timer or by hand |
| **Judgment** | Skills [`ai-upstream-watch`](../../.agents/skills/ai-upstream-watch/SKILL.md) and [`ai-scout`](../../.agents/skills/ai-scout/SKILL.md) | Reading release notes and READMEs against the manifesto and the scorecard needs a model; skills work in Claude Code, Codex and Antigravity alike |
| **State** | `$XDG_STATE_HOME/ai-upstream/state.json`: last `--ack` per source, seen and dismissed repositories | The next run shows only what is new since you last triaged |

## `ai-upstream watch`

| Kind | What it reports | Adoption mode |
| :--- | :--- | :--- |
| `dependency` | Releases newer than the installed version (`version_cmd`, or `cargo_lock` + `crate` for libraries our binaries build with), prereleases, moving tags and other tag prefixes skipped, with the note lines that match the keywords | Upgrade with `ai-update`, then adopt the new options in the owning package |
| `fork` | Upstream commits not yet in the fork branch, compared by patch id (`git log --cherry-pick`); commits whose subject the fork already has (ignoring upstream's ` (#NN)` suffix) are counted as already applied, since a rebased copy changes the patch id. The upstream comes from the `upstream` remote or, with `upstream_url`, is fetched into `refs/ai-upstream/*` without adding a remote. Each one gets a dry run (`git merge-tree --merge-base=<sha>^`, the working tree is untouched) and a list of the files the fork also changed | Cherry-pick with `-x` in an awt worktree |
| `reference` | Releases, plus `feat` / `fix` / `perf` commits since the last `--ack`, with keyword matches (★) sorted first. `commits = false` keeps very busy repositories to releases; `notes_url` reads the headings of a release-notes page when the release body is only a link (VS Code) | Set by the live license: permissive means you may port code and keep the notice; copyleft means reimplement from the behavior; no license means idea only |

```sh
ai-upstream                         # everything, since each source's last --ack (else 14 days)
ai-upstream --kind fork --no-fetch  # fork only, without fetching
ai-upstream --only fut,tuios --since 2026-11-01
ai-upstream --for waymaker --since 30d  # matchmaker fork + television, zoxide, mcat, sesh, yazi, fzf + crates
ai-upstream --json                  # for the skill
ai-upstream --ack                   # after triage: remember this run
```

Limits: the fork dry run tests each commit on its own, so a series of dependent commits can show CONFLICT one by one but apply cleanly in order. PRs from the fork that upstream squash-merged show as not applied.

### What each project watches

| Project | Fork upstream | References | Dependencies |
| :--- | :--- | :--- | :--- |
| `waymux` | — | workmux, tmux-agent-usage, TUIOS, herdr, herdr-core, Orca, T3 Code, VS Code (release notes), agent-deck, Alethe, fut, agtx, Sheprd, Kander | — |
| `waymaker` | matchmaker (AGPL-3.0, like waymaker) | television, zoxide, mcat, sesh, yazi, fzf | nucleo, ratatui, redb (from waymaker's `Cargo.lock`) |
| `lazygitrs` | Blankeos/lazygitrs | lazygit, git-graph, keifu, serie, lumen, gitui, delta, GitLens (ideas only) | worktrunk |
| `workflow` | — | — | Claude Code, Codex, opencode, tmux, ai-memory, ai-jail, ai-usagebar |

## `ai-upstream scout` / `ai-scout`

It searches GitHub with the manifest queries (repositories created in the last `days`, at least `min_stars`) and scrapes the weekly trending pages (all, Rust, Go). It drops archived repositories, forks, manifest sources, and dismissed or already seen ones. Then it ranks what is left in two tables:

- **New repositories:** relevance words matched (minus penalties such as `electron` or `macos only`) times `log(1 + stars per day)`.
- **Trending:** any age, at least two relevance words.

```sh
ai-scout                                    # both tables
ai-scout --days 90 --min-stars 20 --limit 40
ai-scout --track OWNER/REPO --area "P9"     # add it to the manifest as a reference
ai-scout --dismiss OWNER/REPO --reason "course"
ai-scout --ack                              # mark the shown ones as seen
```

GitHub search allows 30 queries a minute. Scout checks the quota first, waits for it if needed, and warns when a search still fails.

## Running it on a schedule

Both commands only read (except `--ack`, `--dismiss` and `--track`), so a weekly run is safe. A plain `ai-upstream > report.md` from a user timer collects the data. The triage needs an agent: start a session, or schedule one, with "use the ai-upstream-watch skill" or "use the ai-scout skill".

## Where the results go

Re-scores, radar rows, deep dives and roadmap items go into the [SOTA benchmark](state-of-the-art-terminal-agent-workflow.md). Adopted options and ports go into the owning package's doc and [the changelog](../CHANGELOG.md).

## Triaged Backlog (4 Nov 2026, updated 16 Dec)

Items gathered by `ai-upstream` across all four projects (`waymux`, `waymaker`, `lazygitrs`, `workflow`) and queued for implementation.

### Ready to adopt, port, or upgrade

| # | Source → project | What | Verdict · license | Effort | Done when |
| :---: | :--- | :--- | :--- | :---: | :--- |
| **U1** | `workmux` 0.1.278 → `waymux` / `codex` | Start Codex with `--no-daemon` from `ai-launch` so hooks run with the session's own `TMUX_PANE` instead of the shared app-server's (fixes the wrong-pane bug at the root and avoids the `clamping Interrupt hook timeout` warning that caused `herdr` to drop Codex hooks; keep `codex-hook` as fallback) | **Adopted & verified 20 Nov** (`ai-launch-exec`, `cockpit-snapshot.py`) · MIT | S | Verified live: two concurrent Codex panes in one directory reported to their own panes with distinct `@ai_session` ids, and P8 passed full `working → permission → working → idle` cycle |
| **U2** | `herdr-core` → `waymux` | Hold a pane's queued message delivery while the user has an unsent prompt draft in that pane | **Ported 13 Nov** (`waymux` 0.14.0) · Apache-2.0 | M | Shipped as `held` status with `queue send` / `queue edit` (`src/api/queue.rs`, `tests/tmux.rs`) |
| **U3** | `yazi` / `mcat` → `waymaker` | Run the terminal-image protocol probe early with a short timeout instead of blocking the first frame (`mcat` 0.6.9 also added `--no-probe` and fixed timeout sequence leaks) | **Port** (open) · MIT | M | Image-capable presets keep previews without the ~110 ms first-frame cost |
| **U4** | `matchmaker` → `waymaker` | Port upstream fixes from `refs/ai-upstream/main`: fewer idle CPU wakeups, preview ANSI resets no longer clearing pane backgrounds (protects transparent `bg = "reset"` popups), HScroll panic fix, and `results.delay_clear` (no blank flash on reload) | **Port** (open) · AGPL-3.0 | M | Picked or reimplemented in `waymaker` with `cargo test` passing and no background flash in transparent popups |
| **U5** | `sesh` 2.33 → `waymaker` | Escape `#` in `wm session` names and start directories so tmux does not expand `#` as a format string (`.` is already handled) | **Port** (open) · MIT | S | A session or directory containing `#` opens without tmux format expansion |
| **U6** | `lazygit` 0.66.2 → `lazygitrs` | Exit cleanly when the active worktree is deleted underneath it (for example `awt` removing a worktree while the popup is open) and speed up rendering on very long diffs (lazygit `#6239`/`#6241`); also review upstream `Blankeos/lazygitrs` `#33`/`#45`/`#49` | **Port** (open) · MIT | S–M | Removing the active worktree exits `lazygitrs` with code 0 instead of panicking or looping |
| **U7** | `ratatui` 0.30.0 → 0.30.2 → `waymaker`, `waymux`, `lazygitrs` | Patch upgrade across the Rust TUIs (`lazygitrs` already on `0.30.2`; `waymaker` on `0.30.0`; `waymux` has no `ratatui` dependency) | **Upgrade** (open for `waymaker`) · MIT | S | `cargo update -p ratatui` and `cargo test` pass in `waymaker` |
| **U8** | `fzf` 0.74.3 → 0.74.5 → `workflow` | Two upstream security fixes (`fzf-tab` loads `fzf`) | **Upgraded** (`fzf 0.75.0` installed) · MIT | S | `fzf --version` reports `≥ 0.74.5` (verified: `0.75.0`) |
| **U9** | `worktrunk` 0.68 → 0.81 → `lazygitrs` / `awt` | `wt merge --branch`, prompting hooks, faster worktree removal (the 0.78 / 0.81 breaking renames do not affect `awt` or our config, which only uses `{{ repo_path }}`) | **Upgraded** (`wt v0.81.0` installed) · MIT | S | `wt --version` reports `≥ 0.81` and `tests/awt_*.test.sh` pass (verified: `v0.81.0`) |
| **U10** | `ai-memory` 3.3.3 → 3.4.1 → `workflow` | After a compaction (`SessionStart` with `source: "compact"`), it injects a post-compaction anchor instead of claiming an open handoff; this stack compacts long Claude sessions daily. The one breaking change, `[[llm_fallbacks]]` with `api_key_env` for `openai-oauth` / `codex` / `cursor`, is not in this config | **Upgraded** (`ai-memory 3.6.1` installed) · MIT | S | `ai-memory --version` reports `≥ 3.4.1` and a compacted session resumes with its anchor |
| **U11** | `ai-usagebar` 1.14 → 1.48 → `workflow` | 34 releases behind on the quota telemetry `ai-quota` reads | **Upgraded** (`ai-usagebar 1.55.0` installed) | S | `ai-usagebar --version` reports `≥ 1.48` and `ai-quota` still shows every agent's % used |
| **U12** | `opencode` 1.19.5 → 2.4.2 → `workflow` | A major version on the `hooker.ts` plugin that reports state to `waymux`; check the 2.x plugin API | **Migrated 24 Nov (`2.4.2`)** · MIT | M | Both `hooker.ts` and `ai-memory.ts` export OpenCode 2.x `{ id, server, setup }`, load cleanly with zero plugin errors, and `waymux` recognizes `opencode.exe` |
| **U13** | `ai-jail` 3.4.2 → 3.7.1 → `workflow` | **Security (`GHSA-x757-f885-jf96`)** PTY `TerminalFilter` UTF-8 C1 lead-byte fix; Linux `aarch64` release archives (`3.6.0`); `--run-summary`/`--teardown-report`/`--egress-log`/`--cpus`; and **default filtered-egress API hosts + `agy` executable discovery for Antigravity** (`3.7.0`/`3.7.1`), unlocking jailed `agy` rows in `ai-launch` | **Upgraded & Adopted 28 Nov (`3.7.1`)** · GPL-3.0 | S / M | `ai-jail 3.7.1` installed (SHA-256 verified); `jail-agy-ask` / `jail-agy` rows + `pin_agy()` verified by `tests/ai_launch_exec_jail_git.test.sh` and `tests/ai_quota.test.sh` |
| **U14** | `ai-memory` 3.6.1 → 3.7.5 → `workflow` | **Security (`GHSA-m7mm-crc8-ffcq`)** tiered overlap-merging credential redaction, hardened user-mode systemd unit (`#2537`), and OpenCode 2.x post-compaction anchor in `session.context` (`#2551`) | **Upgraded (`3.7.5` installed)** · MIT | S | `ai-memory --version` reports `≥ 3.6.5` (verified: `3.7.5`) |
| **U15** | `worktrunk` 0.81.0 → 0.85.1 → `lazygitrs` / `awt` | Documented exit statuses 2–6, 3× faster `wt list --minimal`, lock-free `.git/wt/switch-history.json`, Claude interrupted-turn marker, `step.copy-ignored.include`, nested worktree deletion guard, `wt remove --force` backup, and TOML config schemas | **Upgrade** (Arch `[extra]` still on `0.81.0-1` on 16 Dec) · Apache-2.0 | S | `wt --version` reports `≥ 0.85.1` and `tests/awt_*.test.sh` pass |
| **U16** | `ai-usagebar` 1.55.0 → 1.59.0 → `workflow` | Preserves Claude context reading after `<synthetic>` usage-limit notices and fixes trend reset-instant jitter | **Upgraded (`1.59.0` installed)** · MIT | S | `ai-usagebar --version` reports `≥ 1.55.2` (verified: `1.59.0`) and `tests/ai_quota.test.sh` passes |
| **U17** | `ai-jail` 3.7.1 → 3.9.0 → `workflow` | Native `--protect-git-metadata` (write-protects `.git/hooks`, `.git/config`, `config.worktree`, `.gitmodules` in normal repos & linked worktrees), port-scoped `--allow-host HOST[:PORT]`, Stow-managed global `config.toml` fix (`PR #292`), `Ctrl+Z`/`fg` suspension (`PR #283`), read-only GitHub CI access, and patched `serde_json 1.0.157` | **Upgrade & Adopt** (open) · GPL-3.0 | S | `ai-jail --version` reports `≥ 3.9.0`, `ai-launch-exec` passes `--protect-git-metadata`, and `tests/ai_launch_exec_jail_git.test.sh` passes |
| **U18** | `lazygit` 0.68.0 + `Blankeos/lazygitrs` `f5bd6d4cf` → `lazygitrs` | Diff line-origin blame (`<Enter>` on a diff line jumps to the commit that changed it), unlimited async commit loading (removing 300-commit cap), and wait for auto-fetch before pull + tail of long errors (`f5bd6d4cf`) | **Port** (open) · MIT | M | `<Enter>` on a diff line resolves origin commit cleanly and `cargo test` passes |
| **U19** | `workmux` 0.1.286 (`8e51fdbdf`) → `waymux` | Ignore status hooks emitted by nested subagents running inside a pane's outer agent so nested turns cannot overwrite the parent pane's Cockpit state | **Port** (open) · MIT | S | Nested agent hook in a pane leaves the outer agent's `waymux` state intact (`cargo test`) |
| **U20** | `fzf` 0.76.0 → `waymaker` | `toggle-zoom` action in tmux popups (toggle `75% × 60%` ↔ fullscreen on demand), Kitty image preview fix inside tmux popups (`#4972`), and preview image passthrough escape sanitization (`216fe6607`) | **Port** (open) · MIT | S–M | Popup zoom toggles cleanly without relaunching and Kitty previews render cleanly inside tmux popups |

### Watched, deferred, or rejected

- **Watch (`TUIOS` `main` → `waymux` / `lazygitrs`):** Per-line and per-hunk author/turn attribution (`tuios review --origins`, MIT) with automatic routing of each review note to the agent that wrote its line (`8ed72c735`), `glint` diff highlighting, and 8-byte cell buffer — top defense item before TUIOS v0.14 ships.
- **Watch (`herdr` `#6349` / `fut` 0.45 / `herdr-core` / `delta` 0.23 → `waymux` / `lazygitrs`):** Three converging terminal OSC protocols: **OSC 7501** Program Status Protocol (now 4 multiplexers: Rex, fut, TUIOS `main`, and **`herdr` `main` `#6349`**, [SOTA §2.4](state-of-the-art-terminal-agent-workflow.md#24-fut-mikkerfut-deep-dive)), **OSC 7577** HMAC-authenticated process resume (`herdr-core` `#429`/`#433`, `sheprd`), and **OSC 1717** diff-line metadata (`delta` 0.22–0.23).
- **Watch (`swarmy` 0.2.12 / `gitlens` 19.8.0 / `VS Code` 1.151 → `waymux` / `lazygitrs`):** `PreToolUse` weekly quota limit guard (`swarmy guard`, Apache-2.0); commit agent attribution chips & hiding `refs/agents/*` / `refs/awt-backup/*` from commit graphs (`gitlens 19.8.0`, idea only); Rust/Wasm diff & remote agent session resume (`VS Code 1.150–1.151`).
- **Watch (`Kander` 1.6.4 / `troupe` / `git-mq` → `waymux` / `awt`):** Independent reviewer agent as a delivery gate before `awt ship`, explicit file-overlap ordering, and `git-mq impact` conflict checks / git-refs merge queue ([SOTA §2.2](state-of-the-art-terminal-agent-workflow.md#22-competitor-radar-not-scored)).
- **Scouted 16 Dec (`sources.toml` candidates for `--track`):** `stefanpenner/git-mq` (MIT, git-refs merge queue + `impact`), `Zazel-pixel/injection-guard` (MIT, `PreToolUse`/`PostToolUse` prompt-injection hooks), `renjiegod/godbot` (MIT, `run_with_secret` per-command credential injection), `mcc0x/milo` (MIT, 1-dep Rust review TUI), `fleetlayer/fleetlayer` (Apache-2.0, cross-host ACP control plane), `vshulcz/deja-vu` (MIT, zero-LLM local memory), and `mksglu/context-mode` (ELv2, tool-output context compression).
- **Tracked from 28 Nov scout (`sources.toml`):** `swarmy` (`v0.2.14`), `sessionly` (`v0.13.1`), `dffy` (`v0.7.0`), `imbo` (`v0.2.36`), `troupe` (`v0.7.0`), and `agent-hud-open` (`v0.7.10`).
- **Defer (`redb` 2.6 → 5.0.1 → `waymaker`):** Three major versions behind with breaking API and database format changes; defer until `waymaker`'s frecency store needs a migration.
- **Reject (`Blankeos/lazygitrs` `#41`):** Upstream removes the `Ctrl+G` HEAD toggle that this stack's Dual-Diff review loop relies on. Ten of the nineteen upstream commits are already in the fork under the same subject; `upstream_url` tracks `#44`/`#45`/`#47`/`#49`/`f5bd6d4cf` automatically via `ai-upstream --kind fork`.
