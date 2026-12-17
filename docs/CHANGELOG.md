# Changelog

What changed in these dotfiles, week by week, and **whether it works on a restricted host** (no `sudo`, some apps not allowed). Each entry carries one or more tags from the [Portability Matrix](architecture/portability-matrix.md):

- `portable`: needs only the tool it configures, in `$HOME`.
- `needs: <app>`: works once that app runs (Rust tools such as `wm`, `waymux`, `lazygitrs` run from `~/.local/bin` without root).
- `needs: root`: writes outside `$HOME` or runs privileged commands.
- `host-only`: specific to this machine (Omarchy, Hyprland, its hardware or accounts).

The commit hashes link each entry to the full change (`git show <hash>`). Weeks are ISO weeks, newest first. History before October 2026 is covered by the matrix, not listed here. To draft a new week, run [`scripts/changelog-draft.sh`](../scripts/changelog-draft.sh).

## Unreleased

### Tmux & AI workflow
- Replaced `Ctrl + Shift + 0..9` (`move-window-to.sh`) with native status-bar tab drag reordering (`MouseDrag1Status swap-window -d -t=`), and fixed Cockpit filter-mode key hijacking where printable keys (`o`, `O`, `a`, `A`, `?`, `,`) and `backspace` were bound in `[binds]` instead of `[ui.nav.binds]` only. (`tmux`, `waymaker`) `portable`
- Removed the unused `Prefix + f` (`window_hints`) tmux keytable and status-bar hint overlay, simplifying `tmux.conf` and updating `key-telemetry` / `key-coach` and the keybindings HUD (`Prefix + ?`) to recommend direct `Ctrl + \`` / `Ctrl + 1..9` window jumps. (`tmux`) `portable`

### Shell & git
- `git clone`, `gh repo clone` (Zsh wrappers), and `awt clone` / `awtc` now register the cloned repository working tree in Waymaker frecency (`wm add`, skipping `/tmp` and `--bare` clones) so newly cloned repos appear immediately in the session picker. (`zsh`, `awt`) `needs: wm`

### Desktop
- Added **Quartz v5** (`.shell/install/packages/quartz.zsh`, wired into `install.zsh` and `helpers.zsh`) installed into `~/.local/share/quartz` alongside `utils/.local/bin/second-brain-web`, the `second-brain-web.service` user unit (`http://127.0.0.1:49380`), and the `Second Brain` desktop web-app launcher, rendering `~/dev/github/second-brain` (`Home.md` + `Dashboard.base` via `@quartz-community/bases-page`) without adding `node_modules` to the vault. (`desktop`, `utils`, `.shell`, `intelli-shell`) `host-only`
- Replaced the Waymaker `hypr-border` and `hypr-anim` TUIs (6 scripts/presets) with a standalone, zero-bar-icon Omarchy Quickshell panel plugin (`fecavmi.hypr-look`, `kind: ["panel"]`) featuring live theme-resolved gradient swatches, discrete rotation speed and angle sliders, animation curve cards with live toggle, symlink-safe atomic persistence, and zero-flash `Esc` undo (`Super + Ctrl + Shift + B` for Borders without conflicting with Bluetooth on `Super + Ctrl + B`; `Super + Shift + A` for Animations after unbinding Omarchy's default ChatGPT webapp; plus Omarchy menu). (`omarchy`, `hypr`, `utils`, `waymaker`, `intelli-shell`) `host-only`
- Removed the standalone `ai-sound-switcher` / `hypr-sound` / `ai-sound-preview` / `ai-sound-play` scripts and Waymaker `sounds.toml` preset now that per-event AI sound switching lives self-contained inside the `fecavmi.audio` bar panel (`ai-sounds.sh`). (`omarchy`, `utils`, `waymaker`, `intelli-shell`) `host-only`
- Moved per-event AI notification sound selection (`response`, `question`, `permission`, `error`, `triage`) into the `fecavmi.audio` bar panel (`AI CHIME` section with `h`/`l` cycling, inline sound accordion, and `p`/`m`/click preview), routed `Super + Ctrl + Shift + S` and the Omarchy menu entry straight to it via `fecavmi.audio.sounds` IPC, and upgraded `ai-sound-switcher` and `ai-sound-notify` to manage all five events. (`omarchy`, `utils`, `hypr`, `intelli-shell`) `host-only`
- Added **Handy** (`cjpais/Handy` v0.10.3, MIT) as an on-demand 100% offline FOSS speech-to-text alternative to Superwhisper via `.shell/install/packages/handy.zsh` (extracts the official `aarch64`/`amd64` AppImage to `~/.local/share/handy` with Vulkan GPU acceleration and zero FUSE2/root deps, exposing `~/.local/bin/handy`), stowed `Handy.desktop` and its 256×256 icon in `desktop/`, and added `handy` / `superwhisper` entries to `intelli-shell`. (`desktop`, `.shell`, `intelli-shell`) `host-only`
- Added `.shell/install/packages/usb-quirks.zsh` (wired into `install.zsh` and `helpers.zsh`) to install `/etc/modprobe.d/sionzoon-uas-quirk.conf` (`options usb-storage quirks=5910:13fd:u`), preventing UAS SCSI reset loops and overheating on the SIONZOON SFEW-II-PSSD portable SSD across Linux/Omarchy machines. (`.shell`) `needs: root`
- Replaced the Ente Auth web app launcher with a native `aarch64` Linux build of Ente Auth (`auth-v4.4.27`, installed to `~/.local/share/ente-auth` and symlinked to `~/.local/bin/ente-auth`), updated `Ente Auth.desktop` with the official 512×512 icon, and added `.shell/install/packages/ente-auth.zsh` (which cleans up Flutter/Cargo build caches after install). (`desktop`, `.shell`) `host-only`
- Cloned `omarchy.audio` into `fecavmi.audio` with an `AI CHIME` slider (shows the active time slot, adjusts `ai-sound-volume` via drag or `h`/`l` + arrows, and previews on `Enter`/`m`), and added `info` and `--quiet` to `ai-sound-volume`. (`omarchy`, `utils`) `host-only`
- Added `ai-sound-volume`: a volume for the AI response chimes alone, set by a time-of-day schedule (day, evening and night slots; `0` is silent) that retunes itself when you adjust it with `Super + Ctrl + Alt + h/l` or `← / →`; `ai-sound-notify` and `ai-sound-preview` follow it. (`utils`, `hypr`) `host-only`
- Moved the AI sound switcher from `Super + Ctrl/Alt + S` (which also fired Omarchy's Share menu and the scratchpad move) to `Super + Ctrl + Shift + S`. (`hypr`) `host-only`
- Added an `Ente Auth` launcher (Omarchy web app for `https://auth.ente.io`, since upstream ships no aarch64 Linux build) with its icon, stowed from the `desktop` package. (`desktop`) `host-only`
- Fixed `Super + Shift + \`` sending windows to the hidden Quake console instead of workspace 0 (Omarchy's `code:49` binds were never unbound), and moved the console to `Super + Ctrl/Alt + \`` (toggle) and `Super + Ctrl/Alt + Shift + \`` (move window). (`hypr`) `host-only`

### AI agents
- Added stowed operator-level `ai-memory` home routes (`ai-memory/.ai-memory.toml` → `~/.ai-memory.toml`) for third-party forks without committed markers, and updated `docs/architecture/ai-memory-workflow.md` for the `second-brain` global hub (`[recall] default_global = true`) and `projects` workspace topology. (`ai-memory`) `needs: ai-memory`
- Added `agent-browser` (Vercel Labs' native Rust browser automation CLI) to `.shell/install/packages/agent-browser.zsh` / `install.zsh` and `intelli-shell`, and shipped universal `agent-browser` and `web-doc-capture` global skills in `agents-skills/.agents/skills/` (stowed to `~/.agents/skills/` for Antigravity, Codex, and OpenCode, and symlinked in `claude/.claude/skills/` for Claude Code). (`agents-skills`, `claude`, `intelli-shell`, `.shell`) `needs: agent-browser`
- Unified Antigravity CLI profile isolation into `utils/.local/bin/agy` (`AGY_PROFILE` / `AGY_HOME`, with `agyy` and `agy-wrapper.sh` delegating to it), added Zsh aliases `agy` / `agyfe` (default `fe`), `agyana` (`ana`), and `agyfran` (`fran`), and updated `ai-quota-agy`, `ai-quota`, `ai-launch`, `ai-launch-exec`, and `ai-failover` to auto-discover and launch all logged-in profiles under `~/.local/share/agy-profiles/`. (`utils`, `antigravity`, `zsh`, `intelli-shell`) `host-only`
- Added opt-in jailed Antigravity (`agy`) launch modes (`ai-launch jail-agy-ask` / `Antigravity 󰌾` and `jail-agy` / `Antigravity YOLO`, plus `AI_LAUNCH_JAIL_AGY=1` to promote all `Antigravity` rows to jailed by default with `Antigravity Host`) backed by `ai-jail` 3.7.1's native Antigravity filtered-egress API hosts, stow symlink mapping (`pin_agy()`), git pinning (`pin_git()`), and scoped `waymux` supervision; also fixed `jail_blocker()` false positives when `~/.ai-jail` does not exist and added `Blankeos/lazygitrs` `upstream_url` plus 6 tracked scout references in `ai-upstream/sources.toml`. (`utils`, `intelli-shell`) `needs: ai-jail, agy, waymux`
- `ai-quota-agy` now fetches Antigravity's 7d weekly quota (`Gemini 7d` with even-spend pace and `W` badge, `Claude/GPT 7d`, plus `5h · 7d` launch row pairs and Gemini 4 Carbon / Orchestrator quota mapping) from `retrieveUserQuotaSummary`, and delegates lapsed `agy`/`agyy` token renewal on `--refresh` to the official `agy models` CLI (throttled to once per 10 min) so closed profiles stay live. (`utils`, `agents-skills`) `host-only`
- Fixed `Ctrl+S` prompt stash and `Prefix + v` draft edit in `agy` and `agyy` (`Antigravity` reads `settings.json` `"editor"` or `$EDITOR` only, ignoring `$VISUAL`, and mise's `agy` outranks `~/.local/bin/agy` in `PATH`): `agy-wrapper.sh`, `agyy`, and `ai-launch-exec` now route `$EDITOR` through `ai-prompt`, and `ai-prompt`'s `ready()` checks `EDITOR` / `settings.json` for `agy`; also wired `Prefix + Ctrl+e` to open `workspace-picker.sh --fullscreen` (`96% × 92%`). (`antigravity`, `utils`, `tmux`) `needs: agy, waymux`
- Fixed `ai-quota-agy` failing under `pipefail` when a fresh secondary Antigravity profile (`agyy`) has no `history.jsonl` yet (which dropped both `agy` and `agyy` from `Prefix + a` and `ai-quota`), and added `AI_LAUNCH_DISABLE` / `~/.config/ai-quota/disable` to independently hide inactive CLIs (`claude`, `agy`, `agyy`, `codex`, `devin`) from `Prefix + a` and exclude them from recommendations. (`utils`) `needs: waymux`
- Migrated OpenCode plugins (`opencode/.config/opencode/plugins/hooker.ts` and `ai-memory.ts`) to OpenCode 2.x's default `{ id, server, setup }` export format so both load cleanly on OpenCode 2.4.1 (closing `U12`). (`opencode`) `needs: opencode, waymux`
- Promoted the `waymux` skill to a universal global skill in `agents-skills/.agents/skills/waymux/` (stowed to `~/.agents/skills/waymux` for Antigravity, Codex, OpenCode, and Pi, and symlinked via `claude/.claude/skills/waymux` to `~/.claude/skills/waymux` for Claude Code and Devin, keeping `.agents/skills/waymux` as a repo symlink). (`agents-skills`, `claude`) `portable`
- Removed stale `workmux` hook entries from `codex/.codex/hooks.json` (which caused `Hook failed (exit 127)` on every Codex turn where `workmux` is not installed), keeping only `codex-hook` and `herdr-agent-state.sh`. (`codex`) `needs: codex, waymux`
- Bidirectional cross-session messaging now works with Codex without opening its network sandbox: `waymux mcp` exposes `waymux_list` and `waymux_tell` over stdio MCP on the host (auto-approved in `~/.codex/config.toml`), `waymux tell` accepts freshly opened known agents before their first hook via `#{pane_current_command}` and reports sandbox-blocked `PermissionDenied` explicitly, and `codex/.codex/rules/waymux.rules` allows `waymux tell|list|health` under `on-request` escalation. (`codex`, `waymux`, `intelli-shell`, `agents-skills`) `needs: waymux, codex`
- `ai-launch-exec` now pins git metadata inside `ai-jail`: linked worktrees (`awt`) pass `--worktree` and mount `.git`, common `config`, and `hooks` read-only (blocking `.git` rename/delete with `EBUSY` while `git commit` still works), and normal repos mount `.git/config` and `.git/hooks` read-only (`tests/ai_launch_exec_jail_git.test.sh`, partial P1b). (`utils`) `needs: ai-jail`
- With `waymux` 0.16.0: the daemon holds a `systemd-inhibit --what=idle:sleep` keep-awake lock while any agent is `working` or `background` (`keep_awake = false` in `config.toml` turns it off); queued prompts not yet typed are saved (`~/.local/state/waymux/queue`, `0600`) so they survive a daemon restart without double-typing; and a queued prompt whose end still sits in an idle composer 1.5 s after pasting gets one extra `Enter` (never re-typing the text). (`waymux`) `needs: waymux ≥ 0.16`
- A picker whose pane is killed or respawned no longer aborts with a core dump; it exits in ~11–19 ms instead of ~1.3 s (`wm` 0.10.0, installed in `~/.local/bin/wm` and `~/.cargo/bin/wm`). (`waymaker`) `needs: wm`
- Agents can message each other: `waymux tell <pane> <message>` puts a message in the other agent's queue, typed once it rests and framed as another agent's text with the command to answer; it is in the command palette and the waymux skill (`waymux` ≥ 0.16). (`intelli-shell`, `agents-skills`) `needs: waymux`
- `awt-fan compare` shows what each attempt would cost at API prices next to its tokens (Claude priced out of the box, Codex from `~/.config/awt-fan/prices.json`), and a running fan's attempts carry a `󰘬2/3` badge in the Cockpit (`Prefix + Space`, `waymux` ≥ 0.16). (`utils`, `waymaker`) `needs: waymux`
- Codex started from the launch menu (`Prefix + a`), `ai-failover` or a reboot restore runs with `--no-daemon`, so each session gets its own app-server and its hooks report to its own pane instead of the pane that started the shared server; `AI_LAUNCH_CODEX_DAEMON=1` keeps the shared server. (`utils`, `tmux`) `needs: codex`
- The AI launch menu (`Prefix + a`) and the model switcher (`Prefix + A`) list Antigravity's new Gemini 4 Neon (low to xhigh, now its default) and the two Orchestrator models. Neon and Hydrogen get their own quota (`N` in the badge), and the live quota and model list work again with Antigravity 1.5.13, which keeps its token only in the keyring and ships no `agy-bin` (`agyy` falls back to the mise `agy` too). (`utils`) `needs: agy`
- `awt rm` saves unmerged or uncommitted work to `refs/awt-backup/<branch>` before it trashes the worktree and deletes the branch, prints the command that restores it and logs it in `~/.local/state/awt/backups.log`; `awt sweep` gains per-repository rules (`git config awt.sweepKeep "<globs>"`, `awt.sweepIdleDays` or `--idle DAYS` for clean worktrees nobody touched) and keeps a worktree `awt rm` cannot remove instead of purging it. (`awt`) `needs: wm`
- With `waymux` 0.15.0: Cockpit `y`/`n` move to the next agent waiting on you, `m` mutes a window's sounds and bells while its state still shows, `launch` warns when another agent already works in the same worktree, and new commands `waymux skill setup | status`, `waymux forward <pane> <port>` (a remote agent's dev server on this machine), `waymux send-file <pane> <file | --clipboard>` (a file or screenshot for a remote agent) and the `[approvals] away_deny` standing order are in the command palette. (`tmux`, `intelli-shell`) `needs: waymux`
- herdr shows the live state of Claude Code, Codex, Antigravity, Devin and OpenCode sessions: its integration adds a `herdr-agent-state` hook to each agent's hooks config (Devin's script and the OpenCode plugin live in their packages; Codex's and Antigravity's sit outside them, in `~/.codex` and `~/.gemini/config/hooks`). (`claude`, `codex`, `antigravity`, `devin`, `opencode`) `needs: herdr`
- `Ctrl + S` (no prefix) stashes an agent's draft on every agent, like Claude Code's own `Ctrl + S`, and brings it back by itself once the `/command` ran; shells, Neovim and popups keep their `Ctrl + S`. `Prefix + S` opens the stash & presets picker, where `p` now pins or unpins and `Enter` on the queue tab sends the queued prompt now. Stash moves return in ~90 ms instead of ~280 ms. (`tmux`, `utils`, `waymaker`) `needs: waymux, wm`
- `Prefix + V` stashes now persist: every stash also goes on a stack (`~/.local/state/waymux/prompt-stash.jsonl`, 50 entries, `0600`) that survives a tmux or host restart, and the Command Palette's *AI Prompt Stash & Presets* puts any of them, or a preset pinned at `0`–`9`, into any agent's prompt; `Tab` there shows the pane's delivery queue to edit or drop. `stash --after-cmd` (or `AI_PROMPT_AUTO_RESTORE=1`) brings the draft back by itself once the `/command` ran. (`utils`, `tmux`, `waymaker`) `needs: waymux, wm, jq`
- `ai-prompt` (`Prefix + v` / `V`, `Prefix + A`) now drives OpenCode too, through its `Ctrl+X E` editor key. (`utils`) `needs: waymux`
- `Prefix + F` carries an unsent draft from the limited agent into the replacement agent's prompt. (`utils`) `needs: waymux`
- `Prefix + Z` lists the pane's agent turns (`waymux checkpoint`) with each turn's diff and restores one behind a confirm: `/rewind` for every agent. (`tmux`, `waymaker`) `needs: waymux, wm`
- `Prefix + b` asks a side question (`/btw`) about what a pane is doing, answered by a headless, hook-free `claude -p` / `codex exec` / `agy -p` from the pane's tail and `git status`, without touching its agent. (`tmux`) `needs: claude | codex | agy`
- With `waymux` 0.14.0: a queued prompt waits as `held` while you have a draft in that agent's prompt instead of being pasted into it, and the Prompt Stash's queue tab sends one now (`S`, `waymux queue send`) or edits it in place (`waymux queue edit`); `waymux goal <pane> --check <cmd>` keeps an agent going until a check passes; the Cockpit preview shows the last turn's files and commands; `Prefix + Z` shows each turn's age. (`tmux`, `waymaker`, `intelli-shell`) `needs: waymux ≥ 0.14`
- `ai-inventory` lists the MCP servers and skills of Claude Code, Codex, OpenCode and Antigravity, flags duplicates, missing commands and broken links, and shows each skill's context cost; the Command Palette opens it as a picker. (`utils`, `waymaker`) `portable`
- Agents and scripts get five `waymux` verbs with one exit-status table (3 unknown or ambiguous pane, 4 daemon down): `waymux run --wait` runs a command in a new window or a split without taking the focus and returns its exit status, `waymux wait <pane>` blocks until an agent is idle, `waymux events --json` streams state changes, `waymux report <state>` lets any script show in the status bar and Cockpit, and `waymux api list | describe | call` reaches the JSON-RPC methods without `curl`; all are in the `Ctrl + T` palette. `needs: waymux ≥ 0.13, tmux`
- An agent that ends its turn waiting on its own build, test run or Monitor shows as `background`: a slow honeycomb spinner (`󰫃`→`󰫈`, 2.5 s) in working's blue instead of the thinking spinner, no stall alert, and `Prefix + I` skips it; the window picker shows it as `󰫈`. `needs: waymux ≥ 0.12`
- The Cockpit animates `background` agents with the same slow honeycomb fill as the tmux tab, instead of a still `󰫈`. `needs: waymux ≥ 0.12.1, wm ≥ 0.8`
- `ai-quota`, `ai-quota --visual` (`Prefix + u`) and `ai-launch` now report Antigravity quota as **percent used** (`% used`) like Claude Code instead of percent left, unify color thresholds across all agents on **`0–69%` green · `70–89%` yellow · `90–100%` red**, and fold the 5h prompt sparkline and `1h/5h` prompt counter into the agent header row with column-aligned reset countdowns (`⟳ 1h13m (20:27)`). `needs: waymux ≥ 0.10`
- `ai-launch` and `ai-switch` pick the effort too: `Ctrl + H` / `Ctrl + L` (or `←` / `→`) step a thermal-colored gauge in the footer for the agent under the cursor (`━━●── high`: `low` blue · `medium` green · `high` yellow · `xhigh` orange · `max` red · `ultra` violet). Claude starts with `--effort`, Codex with `-c model_reasoning_effort=<level>`, Antigravity with that model's `-low` / `-high` id, and `ai-switch` types `/effort` after `/model`, so its Claude menu lists only the models. `needs: waymux ≥ 0.10, wm ≥ 0.6`
- The launch menu lists Codex's and Devin's models instead of one `default` row each, each with its own effort scale on the gauge (Codex GPT-5.6-Terra up to `ultra`, Devin through the model id); `AI_LAUNCH_DEVIN_FAMILIES` picks the Devin families (default `swe-1.6-slow`, the only one Devin's free plan starts). `needs: waymux ≥ 0.10`
- `Prefix + A` switches Codex and Devin the same way: their listed models, the effort on the gauge, typed as `/model <slug> --reasoning=<level>` (Codex, this session only) or `/model <id>` (Devin); Codex no longer opens its own picker. `needs: waymux ≥ 0.10`
- Codex panes show working, waiting and idle in the status bar, Cockpit and triage like the other agents, and their session id is kept for `cockpit restore`: its hooks now call `waymux` as well as `workmux` through `codex-hook`, which finds the session's real pane because Codex runs every hook in one shared server (new `codex` package; Codex asks once to trust the new hooks). An idle Codex pane closes without the confirmation popup once it has reported. `needs: codex, waymux, jq`
- `ai-upstream` reports what changed upstream of the AI workflow: dependency releases newer than what is installed, upstream lazygitrs commits with a cherry-pick dry run each, and what the benchmark competitors shipped, with an adoption mode from each license. `ai-scout` ranks new and trending GitHub repositories that could improve it. The `ai-upstream-watch` and `ai-scout` skills turn both reports into decisions. `needs: gh`

### tmux
- Added dedicated `@PILL_BG` (`mix background foreground 14%`) and `@PILL_FG` (`mix color4 foreground 40%`) tokens in `tmux-colors.conf.tpl` and `theme-helper.sh` for the left/right status bar pills, fixing low contrast on Omarchy 4.x themes like Starship (`1.56:1 → 7.15:1` WCAG AAA) while keeping `@SEGMENT_BG` (`color8`) intact for pickers and borders. (`tmux`) `portable`
- Added real-time Shortcut Coach (`key-coach` / `key-telemetry.py coach`): an event-driven `systemd --user` path watcher (`key-coach.path` on `~/.local/state/flow/keys.tsv`) plus a zero-fork Zsh `preexec` matcher (`_key_coach_preexec`) that sends low-urgency, self-replacing `notify-send` toasts (with headless `tmux display-message` fallback, 180 s per-rule cooldown, 20 s global gap, and `on`/`off`/`snooze` controls) whenever a mouse tab/pane click, suboptimal Cockpit path, or slow shell command has a faster $H=0$ shortcut. (`tmux`, `utils`, `zsh`, `intelli-shell`) `portable`
- `Ctrl + H/J/K/L` reach the app in a single-pane window (zsh history search on `Ctrl + K/J`, clear on `Ctrl + L`, Claude Code's `Ctrl + J` newline) instead of being taken by vim-tmux-navigator with no pane to move to; with a split they still move between panes. (`tmux`) `portable`
- `Prefix + C-Space` opens the Cockpit like `Prefix + Space`, so CapsLock still held on the second tap is no longer a dead `send-prefix`; nested tmux in a popup keeps `C-Space` from the popup table. (`tmux`) `needs: waymux`
- `Prefix + j` is the only triage jump to the next agent waiting on you (no Shift): `Prefix + I` and `Ctrl + Shift + I` are gone. (`tmux`) `needs: waymux`
- `Ctrl + S` is the only key that stashes an agent's draft: `Prefix + V` is gone; `ai-prompt stash` (no auto-restore) stays in the `Ctrl + T` palette and the CLI. (`tmux`, `utils`) `needs: waymux`
- The close confirmations (`Prefix + w` / `x` / `W`, `d` in the window picker) ask one question (`Close tab 1?`), say in one line what closing stops, and list only busy agents, each with its own agent icon in the status bar's state color: one warning icon instead of five, and the Waymaker popup footer `y Close │ n/Esc Keep`. `portable`
- After a reboot, an agent started with its permission prompts off (`Claude YOLO`) resumes with them on; start it again from `Prefix + a` to turn them off. `needs: waymux, ai-jail`
- Pickers draw their first row in about 25 ms instead of about 135 ms inside tmux: 17 presets that never show images skip Waymaker's terminal-graphics probe. `needs: wm`
- Tab completion (`ftb`) and the Neovim picker lose the black selection strip and get a bold cursor row. `needs: wm`
- The keybindings HUD runs the real triage jump for `Ctrl+Shift+I` and `Prefix + I` (it named a script that no longer exists). `needs: waymux`

### Other
- Fixed `fecavmi.workspaces` bar pills missing open workspaces and rendering black colors under Omarchy 4.x: the widget now tracks per-monitor workspace blocks (`1–10`, `11–20`, …) from `$XDG_STATE_HOME/omarchy/monitors/workspaces`, resolves each bar's monitor block and visiting guest workspaces, syncs on `workspacev2`/`moveworkspacev2`/`changeworkspaceid`, focuses block slots via `o.workspaces.focus(...)` while keeping workspace `0` (`name:zero`), and qualifies theme colors via `Commons.Color`. (`omarchy`) `host-only`
- Five variations of the Antigravity particles Starship preset: `ascent` (dots gather from below and evaporate upward), `cascade` (no ground, each body rains into the next over a spectrum, robust to missing modules via `prev_bg`), `daylight` (a white paper pill with confetti dots), `stardust` (zero background, text in its own dust cloud) and `comet` (bow shock in front, white-hot fading tail behind). (`starship`) `portable`
- New Starship preset `5-antigravity-particles`: segments condense out of and rain back into a dark particle field in Braille dots (`⣿⡷⠕⠂`), each dot its own color, in the palette of the antigravity.google particle shaders; each module carries its own chains, so missing modules leave no orphaned glyphs. (`starship`) `portable`
- Five new art-inspired Starship presets, each with its own glyph chain: Turner's *Rain, Steam and Speed*, Monet's *Impression, Sunrise* (the clock is the sun), Kandinsky's Bauhaus forms, Kilauea pahoehoe lava cooling along the blackbody curve, and Seurat's *La Grande Jatte* (two-color pointillist Braille seams). (`starship`) `portable`
- Two more art and science Starship presets: Rothko's *No. 14, 1960* (four-cell feathered edges of left eighth blocks, an 8-subpixel OKLab gradient per cell) and Fraunhofer's solar spectrum (CIE 1931 colors, two wavelengths per cell, absorption lines K, H, F, Mg b, Na D and H-alpha at their true positions). (`starship`) `portable`
- The bar's power widget is `fecavmi.power`, a clone of Omarchy's that says "Fully charged" instead of "Charging" when the battery is full on the charger (the Apple gauge stops at 99.96%, short of the 100% the stock widget wants). (`omarchy`) `host-only`
- The battery charge limit is Omarchy's own (`omarchy-battery-charge-limit 80`, kept across reboots by asahi-scripts and omarchy-mac) instead of the `battery-charge-threshold` service, which `battery.zsh` now removes; `battery-threshold`, `battery-calibrate-auto`, `battery-health` and `battery-menu` work on the limit directly; `battery.zsh` also finds its sudoers drop-in again (it looked one directory too high and never installed it). (`battery`, `.shell`) `host-only`, `needs: root`
- Omarchy's Glassy window mode blurs harder (`size 8`, `passes 3` instead of 4 and 2) through `hypr/glassy.lua`, and `glassy-tune` opens a Waymaker tuner to change the window mode and the top bar background (`blur`, `transparent`, `opaque`), pick a blur preset (`omarchy`, `strong`, `frosted`, `crystal`, `deep`), change opacity and every blur value live (`h`/`l`), set each app to `blur`, `transparent` or `opaque` (`Space`), keep them (`Enter`) or undo (`Esc`). (`hypr`, `waymaker`) `host-only`, `needs: wm`
- `install.zsh` installs Google Chrome (`google-chrome` from the AUR, which builds for aarch64). (`.shell`) `host-only`, `needs: root`
- `install.zsh` installs `JetBrainsMono Nerd Font Propo`, which Ghostty and Kitty use, into `~/.local/share/fonts`, since Omarchy's `ttf-jetbrains-mono-nerd-basic` dropped the Propo faces. (`ghostty`, `kitty`) `portable`
- `.zshrc` loads Omarchy's default aliases, functions and envs from `$OMARCHY_PATH` (`/usr/share/omarchy`), where Omarchy now installs them, instead of the removed `~/.local/share/omarchy/default`. (`zsh`) `host-only`
- `stow-relink` (with `stow-relink.path`) puts back the `shell.json` symlink that Omarchy's shell replaces with a plain file on every bar change, after saving the new content into the repo. (`utils`, `omarchy`) `portable`
- `shell.json` follows the Omarchy 4.5 bar schema: the bar is `glassy` (the `background` key replaces `transparent`), the removed `centerAnchor` is gone, the `ai-usagebar` widget (never installed as an Omarchy plugin) is off the bar, and the Superwhisper panel stays in the tray's drawer as Omarchy ships it, beside Bitwarden, which now starts at login straight to the tray (`hypr`); `hyprland.lua` gains the stock `omarchy_default_gestures` hint. (`omarchy`, `hypr`) `host-only`
- `omarchy-clean reset | status | remove` keeps a stock Omarchy test user, created like the installer creates the owner (`/etc/skel` + `omarchy-provision-user`), to try each update's new defaults without these dotfiles. (`utils`, `intelli-shell`) `host-only`, `needs: root`
- `install.zsh` now builds `wm` (waymaker) and `lazygitrs` from GitHub with cargo, so a fresh machine gets every picker and `Ctrl + G` without hand-built binaries; the [bootstrap README](../.shell/install/README.md#3-fresh-omarchy-install) has a fresh Omarchy 4.5 install checklist. (`.shell/install`) `needs: cargo`
- `Super + `` ` `` switches to workspace 0 again (and `Super + Shift + `` ` `` moves a window there): Omarchy's stock Quake console bindings on that key are unbound, and workspace 0 binds the `dead_grave` keysym instead of keycode 49, which the Apple ISO key does not send; the workspace is now named `zero` (Hyprland rejects the name `0`), and the bar still labels it `0`. (`hypr`) `host-only`
- The Omarchy logo on the bar is drawn about twice its stock size (`logoSize` in `fecavmi.menu/BarWidget.qml`), the workspaces are back on the left of the bar, and the bar gains the Elsewhen world clock (São Paulo, London, Dubai, Tokyo, Los Angeles). (`omarchy`) `host-only`
- The Omarchy menu plugin moves the selection with `Ctrl + J` / `Ctrl + K` (and `Ctrl + N` / `Ctrl + P`) like Vim, besides the arrow keys. `host-only`
- Every `wm` picker exits on the first `Ctrl + C` (the new `Abort` action), and `?`, `shift-?` and `*` (help, switch preview, bookmark) act only in navigation mode, so they can be typed into the query; `F1` still opens help. `needs: wm ≥ 0.7.2`
- The `git` package now manages the global ignore file (`~/.config/git/ignore`), which also ignores lazygitrs's `.lazygitrs.port` runtime file in every repository. `portable`

### Docs
- Agent workflow benchmark re-audited on 20 Nov: score rose from 8.82 to **9.05 / 10** after `waymux` 0.15.0 / 0.16.0, `waymaker` 0.10.0, dotfiles improvements (U1, P6b, P9, P10, P13, Enter retry, `wm` exit-after-kill crash fix, Cockpit first-frame test, partial P1b `pin_git()`), and live P8 Codex verification (State 9.25 → 9.5); moved shipped items to §8.2 Done and synced the open roadmap, Waymux, TUIOS, Upstream Watch, Cockpit, Status Bar, Popups, and Waymaker docs.
- Agent workflow benchmark re-audited on 4 Nov: still 8.75 / 10 against TUIOS 8.18; fut added at 6.13, Orca 1.4.248 and T3 Code 0.1.7 re-scored, seven new entrants in the radar.

## 2026-W45 (2–8 Nov)

### AI agents
- `Prefix + F` continues an agent that hit its usage limit in the next agent with quota, in a new window beside it, in the same `ai-memory` workstream; Claude's `StopFailure` hook marks the limited pane red with `usage limit` (d6400b6). `needs: waymux ≥ 0.9, ai-memory`
- `waymux` 0.9.0: type a prompt into an agent and read its last turn's diff from the phone page; pair with `waymux phone-token --prompt --url` (waymux repository). `needs: waymux ≥ 0.9, tailscale`

### Docs
- Agent workflow benchmark re-audited against TUIOS 0.12 and Orca 1.4.246: 8.75 / 10 against 8.18 (814c4a5).
- New [Portability Matrix](architecture/portability-matrix.md) and this changelog.

## 2026-W44 (26 Oct – 1 Nov)

### AI agents
- Claude starts inside `ai-jail` with permission prompts on by default in `ai-launch`; `Claude YOLO` turns prompts off, `Claude Host` runs unjailed (4d6d91c, 691b890). `needs: ai-jail`
- Jailed Claude stays under `waymux` supervision through a hook token scoped to its own pane (acd15e8). `needs: waymux, ai-jail`
- `agent-sudo` approval popup and the `agent-sudod` bridge let a jailed agent ask for a privileged command that you approve with `y`; early keys are ignored and agent-written code is flagged (e765505, c1a4b80). `needs: root` (by design), `ai-jail`
- `awt-fan` runs one prompt in up to 8 worktrees across agents, gated on quota, with a compare popup, sandboxed test checks and token counts (8817f1b, 32dfe64). `needs: waymux, wm, ai-jail`
- `Prefix + A` switches the model or effort of the agent in the current pane in place; `Prefix + v` / `Prefix + V` edit or stash its prompt draft (f53e6b5, e33fe06, fe0bd8c). `needs: waymux`
- `ai-launch` also offers Devin and Codex (9d0ec48); `cnm` starts Claude without `ai-memory` (e021db2, 5fa1cc0). `portable` for `cnm`
- `ai-launch`, `ai-quota`, `ai-switch`, the Cockpit and triage became thin wrappers over `waymux launch / quota / switch / cockpit / triage` (2dc053b, 19f300c, 3a03f2b, 09dd2dc, dc8b2d6). `needs: waymux ≥ 0.8`
- `ai-memory` config moved out of its data dir; Claude in `ai-jail` starts through `ai-memory run` (baebdcb, 11fdff5, 093f7cc). `needs: ai-memory`
- `openbot` wrapper and installer (e3c2c71). `needs: bun`

### tmux
- The Cockpit comes back after a reboot: a snapshot is taken at shutdown, and the first tmux session restores every pane and resumes each Claude the way it was started (e08bfb2, 8e99fc9, e46cd44, 3c43655). `needs: waymux`; the shutdown snapshot uses a user unit (no root)
- Popup look unified: cyan `│` cursor bar from the first frame, no black selection strip, unselected rows dimmed in selection menus (b9d9558, ee58371). `needs: wm`
- Recommended-agent marker standardized across the usage and launch popups (9a719c3, b7d2513, 3f4c762, 3632a27). `needs: waymux`
- Personal keys layered over Waymaker's bundled pickers (9d4eddb). `needs: wm`

### Shell & git
- `core.fsmonitor` is off for every git on the host, so an agent-written repository config cannot make your prompt run a program (3389ec2). `portable`
- `awt` refuses unknown flags instead of reading them as branch names (dd78587). `portable`

### Other
- Kanagawa Starship presets added, the Chroma Crest set removed (fced721, ebfb2dd, e4a3abb). `portable` (starship)
- Hermes, Bitwarden CLI and openbot added to the installer (3c5060f, fd4adac). `needs: root` (installer)

## 2026-W43 (19–25 Oct)

### AI agents
- Quota-aware agent selection: `ai-quota` reads Claude's 5h / 7d usage and Antigravity's quota per model group; `ai-launch` ranks CLI × model rows by quota; `Prefix + a` opens the launcher, `Prefix + u` the visual quota popup (0307c0d, 423ff4b, 597e4a0, f67d9bf, af6c778, 2fe3583, 873495c). `needs: waymux, wm`; Antigravity rows `host-only`
- Claude Code prompts can be answered from the Cockpit through the held `PermissionRequest` hook (50e155a, f4f3bf6, c263b65). `needs: waymux`
- Claude agent-state hooks and window icon; the repository's agent skills linked into `~/.claude/skills` (ef93096, 7e9ecf5, 66959ff, 3c7b5c2). `needs: claude`
- Devin CLI package with `waymux` hooks (2b4e67a). `needs: devin`
- Every program and state glyph comes from the `waymux` icon registry; each agent state has its own glyph shape (d60c836, c96afb7, f9579ff). `needs: waymux`

### tmux
- The review state (`󰷋`) clears only after a real review in lazygitrs, not a glance (1bb7b6b). `needs: waymux, lazygitrs`
- Key telemetry logs shortcut presses and mouse clicks and suggests faster paths (3002516, bca36d1). `needs: waymux`
- VS Code-style command palette on `Ctrl+Shift+P` (fea50f5). `needs: wm`
- Gradient popup frames and a themed confirm modal replacing `gum confirm` (45a2389, f08c3a1, 52c79f2). `portable` (tmux)
- `Prefix + w` no longer auto-repeats; focus tracking runs in the background; `move-window-to` clamps to the last window (7b8b328, 2db52e9, 2c9a2e5). `portable` (tmux)
- Theme resolution centralized with a non-Omarchy fallback (`THEME_COLORS_FILE`) (9c2f91f). `portable`
- Waymaker presets moved into the `waymaker` package; legacy `mm` references replaced by `wm` (5d354ba, c3fe2e2). `needs: wm`

### Shell, git & stow
- Migration from `acpd` to `waymux` completed across the dotfiles (5b5e57c, 0056cc3, 2b2bb06). `needs: waymux`
- `awt` fetches in the background on worktree switch instead of pulling, and new worktrees accept Claude Code edits while still asking before `git push` and PR actions (8042828, b4a02b5, 6b9de77). `portable` (git)
- User-facing messages translated to English (859c152). `portable`

### Starship
- Dozens of art-inspired presets (Great Wave, Kanagawa, chroma gradients, pattern art, landmarks, scenes, Kintsugi, Bioluminescence) and opt-in prompt-art zsh modules; the preset switcher gained hot-reload preview, category filters and delete (63f47e0 … 3894b55, d640627, 3497b87, 4bac3e0, e6eb615). `portable` (starship); the switcher is `host-only` (Omarchy)

### Desktop
- Machine-local Hyprland config and automatic gaps on Apple hardware (4b8f9e3). `host-only`
- fcitx5 input method set back and forth between US and US International (3524c20, 57b91b4, c4a6c5f). `host-only`

## 2026-W42 (12–18 Oct)

### tmux & Cockpit
- Cockpit grew into the main agent HUD: live diff, prompt input, preview resize, guarded agent actions, PR navigation, `g` toggle to lazygitrs and back with the cursor restored, `Tab` to the `awt` popup, live preview streaming (a542e9d, 3ed38b3, 6d512a2, 10b0328, b5bdd10, 38f8956, b5da02f, 346546f). `needs: waymux, wm, lazygitrs`
- lazygitrs review bridge: per-line notes batched to the agent pane, multi-pane urgency, turbo hunk staging (141a996, 4869fd8, efdb461). `needs: lazygitrs, waymux`
- Close guards: closing a window or session with a working agent asks first, idle agents close at once; Undo Close Tab restores the window index and resumes the agent (c4e731a, 470dd28, ffb99a3, 8351716, b263216, 0f6daa2). `portable` (tmux) for the guards; resume `needs: claude / codex`
- Scrollback view modal with Markdown and Mermaid (50832ac). `needs: wm`
- Hybrid golden-grid layout and the one-accent footer rule for every popup (1dc34b1). `needs: wm`
- Cockpit latency work: no media probe, no periodic reload, zero-fork parsing (e101a2f, c0ed918, e75c523). `needs: waymux`
- tmux 3.8 installer; popups call `display-popup` directly; `tmux-popup-isolate` retired (c51d155, 04aba6b, a0c4117, 1f1bad0, f61bfe6). `needs: tmux ≥ 3.8`; installer `needs: root`
- `Prefix + D` opens the workmux dashboard (9ad25d6). `needs: workmux`
- Window icons for agy, Codex, Muse and Claude (5772ab5, f2f2dfa, 444a812). `portable` (tmux)

### AI agents & daemon
- `waymux` replaced `acpd` as the daemon behind hooks and bindings; the stow package was renamed (a48971f, 10400af, 66cc32f). `needs: waymux`
- `agyy` launcher for a second Antigravity account (5936185). `host-only`
- `update-ai-workflow` (`ai-update`) manages the AI tool updates (5627385, fc4ce14). `needs: root` (installs packages)
- Sound notification paths isolated per event (fe37252). `needs: waymux`

### Shell, git & storage
- `awt` single-pass queries and dirty-state migration (`-W`) (0fb8b3b). `portable` (git)
- `dev-gc` storage hygiene and `awt sweep` upgrades (c14878d). `portable`
- Waymaker presets lost their `Alt` chords and gained the native previewer (b317260). `needs: wm`

## 2026-W41 (5–11 Oct)

### tmux & Cockpit
- Unified Cockpit picker for the agent fleet and windows on `Prefix + Space`, with a lazygitrs bridge, view cycling, a task prompt, PR CI status and worktree actions (c080dda, 70aac12, 9448c77, 1935c2f, 7a61af8, 845f32c). `needs: wm`; agent rows `needs: waymux`
- Zero-latency help toggle in the preview (8cd3f76). `needs: wm`
- Session topology snapshot and post-reboot restore (136b134). `portable` (tmux, python3)
- Flow telemetry: human response latency and a deep-work heatmap (3581031). `portable` (tmux)

### Agents & git
- Proactive agent supervision, auto-dismiss on focus and a `wait` RPC in the daemon (1801b81). `needs: waymux`
- `awt reap` and `awt sweep`; pre-merge `just check` gate and test-status trailers (`gtest`) (dcb24f7, 8ec172f, 6cbc48c). `portable` (git)
- `Alt` removed from lazygitrs and Ghostty bindings (5290bc2, fc13ade). `portable`

## 2026-W40 (28 Sep – 4 Oct)

### tmux
- Window and session pickers: switch between them, live AI session title and conversation preview, `/` filter, index dot column, `n` creates a window (b0001e3, 3c1353e, 934cb70, c484152, d9d8ed6, e2f9a33, 04ec84c, 0867303, 1ad5711, 351aa8e). `needs: wm`

### Shell & keyboard
- `Ctrl+S` reaches TUIs (flow control off) (2acfc33). `portable`
- keyd overload tap timeout so a held CapsLock no longer sends a stray `Esc` (5966479). `needs: root` (keyd)
- Ctrl+Backspace and tmux window keys in foot, Alacritty and Ghostty (335acf7). `portable`
- Waymaker zsh integration replaced the `mm` plugin; jump and transfer aliases deduplicated (4ac3fa7, 400a83d, 4c723a7). `needs: wm`

### Agents & remote
- `acpd` daemon, its CLI and the remote agent workflow (the predecessor of `waymux`) (01bb53a, abde4bf). Superseded by `waymux`
- Tailscale and mosh installers (bdef69a). `needs: root` (installer); tailscale itself may be forbidden on managed hosts
- herdr config (9311f65, 1d2f2b8). `portable` (herdr)

### Desktop
- Hyprland home-row `Super+Ctrl` navigation and per-machine monitor scale (2e9b509, ae8a544). `host-only`
- Antigravity desktop entries; Kitty font set to JetBrainsMono Nerd Font Propo (cba4eb8, ea709b4). `host-only`
