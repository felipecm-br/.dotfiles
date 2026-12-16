# Utils & useful commands

This repo ships a small set of helpers in `utils/.local/bin/` (stowed to `~/.local/bin/`), plus a
much larger set provided by Omarchy under `~/.local/share/omarchy/bin/`. The most useful ones:

## Repo helpers (`~/.local/bin/`)

These come from the [`utils`](../utils), [`awt`](../awt), [`waymux`](../waymux), [`waymaker`](../waymaker), [`git`](../git), and [`battery`](../battery) stow packages.

| Command | Purpose |
|---------|---------|
| `cockpit` | Open the AI Fleet & Tmux Window Cockpit HUD (`cockpit-picker.sh`) from any terminal pane. |
| `cockpit snapshot [--quiet]` | Capture active Tmux sessions, windows, panes, CWDs, running commands and the session of each live agent to `~/.local/state/cockpit/session-topology.json`. |
| `cockpit restore [--dry-run]` | Rebuild every saved session, window and pane at its layout, and resume each saved Claude in its own conversation, started the way `ai-launch` started it. Runs by itself on the first tmux session after a reboot (`--auto`; off with `set -g @cockpit-auto-restore off`) ([details](architecture/cockpit-topology-snapshot-and-restore.md)). |
| `cockpit-shutdown-save` | Run by `cockpit-shutdown-save.service`: holds a logind delay lock and runs `cockpit snapshot` when the host begins to shut down. |
| `flow-telemetry` | Query `~/.local/state/waymux/telemetry.jsonl` to display deep work blocks, interruption heatmaps, and agent triage metrics. |
| `waymux-cli <subcommand>` | CLI client for the `waymux` daemon (`health`, `list`, `approve`, `deny`, `input`, `kill`, `window-new`, `pane-split`, `pane-capture`, `pane-send`, `popup`, `status`). |
| `awt` / `awc` / `awp` / `awtc` | Agent Worktree Orchestrator (`awt`), 5-step creation wizard (`awc`), floating worktree popup (`awp`), and `.bare` repository cloner (`awtc`). |
| `wm` / `mm` / `wm-ftb` | Waymaker Rust TUI picker engine (`wm`), compatibility alias (`mm`), and zero-fork `fzf-tab` completion binary (`wm-ftb`). |
| `sesh` | Drop-in compatibility wrapper delegating `sesh connect`, `sesh list`, and `sesh last` to native `wm session`. |
| `gc` / `sgc` / `gtest` | AI-assisted conventional commit generator (`gc`), smart multi-commit splitter (`sgc`), and automated pre-commit test/lint runner (`gtest`). |
| `agy` / `agyy` | Antigravity CLI wrapper (`agy`, cleans up Tmux/Lazygitrs icons on exit) and secondary isolated profile/account launcher (`agyy`). |
| `ai-quota` | Quota telemetry for `claude` / `agy` / `agyy`: 5h·7d usage, burn %/h, projection at reset, live sessions, recommendation (`-v` / `--visual`, `--json`, `--badge`, `--recommend`, `statusline`; `Prefix + u` opens `ai-quota-popup.sh`). See [Quota-Aware Agent Selection](architecture/quota-aware-agent-selection.md). |
| `agent-sudo` | `agent-sudo [-r REASON] [--no-sudo] -- CMD...` opens a themed tmux approval popup (`y` approve, `n`/`Esc` deny), runs `sudo CMD` with the password typed only into the popup, and returns output + exit code to the agent. Inside ai-jail it transparently uses the `agent-sudod` bridge. See [agent-sudo popup](tmux/agent-sudo-popup.md). |
| `agent-sudod` | Host loopback daemon (`127.0.0.1:49375`, systemd user unit) that relays jailed agents' `{argv, cwd, reason}` requests to `agent-sudo`; it never exposes tmux. |
| `ai-launch` | CLI × model launch menu with live quota per row (cursor on the recommended row); Waymaker `startup_command` for new sessions. `--auto` starts the recommendation directly, `ai-launch claude --model sonnet` forces one (`claude`, `agy`, `agyy`, `devin`, `codex`; only installed CLIs get menu rows), the Claude rows and `--auto` run Claude in ai-jail with prompts on wherever ai-jail can run (`ai-launch jail-claude-ask`; `AI_LAUNCH_JAIL=0` opts out), `Claude YOLO` runs it jailed with prompts off (`ai-launch jail-claude`), `Claude Host` unjailed, `--peek` previews, `--pick` prints the menu choice (backend of the `Prefix + a` popup). `ai-quota --refresh` is run every 2 min by `ai-quota-refresh.timer` so the popups never wait on the API. |
| `awt-fan` | One prompt, N agents in N worktrees (`awt-fan new [-n N] [-a claude,codex,agy] [-b base] -- <prompt>`, 1–8 attempts, agents cycle). `ai-quota` gates it: red agents are refused, yellow ones get one attempt (`--force` overrides). `awt-fan compare` opens the attempts in a 40/60 Waymaker popup (`Enter` jump, `T` test, `J` read-only Claude judge, `S` keep: commit, merge into the base, remove every attempt; `d` drop; `Ctrl+R` reload), and both removals name the ignored files they delete first. Each row shows the attempt's check (`✓`/`✗` with its time, `…` running, `~` the attempt changed since) the tokens its agent spent (Claude and Codex session logs, cache reads excluded; `—` for agy) and what they would cost at API prices (cache writes and reads priced; Claude's table is built in, Codex prices come from `~/.config/awt-fan/prices.json` as `{"codex": {"<model prefix>": {"input": …, "cached_input": …, "output": …}}}` in USD per million tokens, which can also override Claude's under `"claude"` with `cache_read`; `—` when a model has no price). Each attempt's pane is tagged `@awt_fan <n>/<N>`, so the Cockpit shows the running fan as `󰘬2/3` badges on its rows. `awt-fan check ID [--no-jail] [-- CMD]` runs the project's tests (detected from `Cargo.toml`, `justfile`, `package.json`, `go.mod`, `Makefile`, `pyproject.toml`, or the command given, then remembered) in each attempt, one after another in the background, inside `ai-jail` with no network, since the tests are code the agents wrote; Cargo attempts share one target directory per fan with their own crates rebuilt, removed when the fan is kept. `ls`, `preview`, `check`, `judge`, `keep`, `drop` work from the shell too; state in `$XDG_STATE_HOME/awt-fan/`. |
| `ai-switch` | Change the model or effort of the agent running in a tmux pane **in place** (`Prefix + A` popup): types `/model <id>` or `/effort <level>` into the agent, so the window and conversation stay. `ai-switch sonnet` / `ai-switch high` switch directly, `--peek` prints the rows or the command, `--agent` prints the pane's agent and current model. Never submits a half-typed prompt: it is stashed with `ai-prompt` and restored after the switch. |
| `ai-prompt` | Prompt draft of the agent in a tmux pane, moved through the agent's own external-editor key: `edit` opens it in Neovim in a popup over the pane (`Prefix + v`; `:wq` apply, `:cq` cancel), `stash` toggles it aside and back so a `/command` can go first (`Ctrl + S` runs it with auto-restore), `take` / `put` are the two halves (used by `ai-switch`). It is `$VISUAL` (set in `zsh/.zshenv`) and Antigravity's `$EDITOR` (set in the `agy` wrapper); any caller that is not an agent on a terminal (git, crontab, tools the agent runs) gets `$EDITOR` unchanged. Agents started before `$VISUAL` was set need a restart. Every stash is also recorded on a persistent stack (`~/.local/state/waymux/prompt-stash.jsonl`, `0600`, 50 entries, invisible characters stripped), so it survives a restart and can go into another agent: `picker` (Command Palette *AI Prompt Stash & Presets*), `list`, `send <id>`, `preset <0-9>`, `save <0-9> [text]`, `pin` / `unpin` / `drop` / `edit-entry <id>`. `key` is the `Ctrl + S` entry: the stash with that auto-restore, `Ctrl + S` passed through when the pane has no agent, and Claude Code's native stash for a Claude started before `$VISUAL`. `stash --after-cmd` or `AI_PROMPT_AUTO_RESTORE=1` brings the draft back by itself once the `/command` ran. Supports Claude Code, OpenCode (`Ctrl+X E`), Codex, Antigravity and Devin. |
| `ai-inventory` | MCP servers and skills configured for Claude Code, Codex, OpenCode and Antigravity in one TSV, flagged `dup` (loads twice in one CLI), `shared`, `missing` (command not on `PATH`), `broken` or `no-skill-md`, with each skill description's context cost in tokens. `--picker` shows it in a popup (Command Palette *AI MCP & Skill Inventory*). |
| `update-ai-workflow` / `ai-update` | Comprehensive CLI manager to audit and update all AI workflow dependencies (`tmux`, Nerd Fonts, `codex`, `agy`, `antigravity-ide`, `claude`, `opencode`, `waymux`, `ai-suite`, `worktrunk`, `mise`). `ai-memory` latest is resolved live (AUR for pacman installs, GitHub otherwise) and updated via `yay` or cargo, then the daemon is restarted; see [ai-memory workflow](architecture/ai-memory-workflow.md). Supports `--check`, `--update`, `--all`, and `--only <comp>`. |
| `ai-upstream` / `ai-scout` | What changed upstream of the AI workflow and what is new on GitHub, from `~/.config/ai-upstream/sources.toml`. `ai-upstream` (`watch`, `--for waymux|waymaker|lazygitrs`): dependency releases newer than the installed version with their matching note lines, the waymaker (matchmaker) and lazygitrs forks' missing upstream commits with a cherry-pick dry run each, and each project's reference releases and commits since the last `--ack`, each with an adoption mode from the live license. `ai-scout` (`ai-upstream scout`): new and trending repositories ranked by relevance and stars per day, minus the ones tracked, seen or dismissed (`--track`, `--dismiss`, `--ack`). Gathering only; the `ai-upstream-watch` and `ai-scout` skills do the triage. See [Upstream Watch & GitHub Scout](architecture/upstream-watch-and-scout.md). |
| `ai-memory-clean [--apply]` | Audit and prune stale observations, orphan sessions, and duplicate entries in `ai-memory`. |
| `openbot [dev\|setup\|cd\|<script>]` | Runs the local OpenBot checkout (`~/.local/share/openbot`, cloned by `.shell/install/packages/openbot.zsh`): `dev` (default) starts app + server, `setup` creates `.env`, any other name runs that `package.json` script. |
| `ai-sound-switcher [status [--json]\|set <event> <path\|none>\|preview <path>\|reset [event]\|<event>]` | Manage Waymux AI notification sounds per event (`response`, `question`, `permission`, `error`, `triage`). Powers the per-event sound picker inside the `fecavmi.audio` bar panel (`Super + Ctrl + Shift + S` jumps straight to it; `h`/`l` cycles inline, `Enter`/click expands all curated AI, system, and custom sounds, `p`/`m`/right-click previews) and still works as an interactive `wm -o sounds` TUI from a terminal. |
| `ai-sound-volume [get\|info\|up\|down\|set N\|status\|edit\|reset]` | Volume of the AI response chimes only (independent of the system volume), driven by a time-of-day schedule in `~/.config/omarchy/sounds/ai-volume.schedule` (default `day 08-20h 70%`, `eve 20-23h 40%`, `night 23-08h 15%`; `0` is silent; slots may cross midnight). `up`/`down`/`set` rewrite the slot you are in and preview it, so the schedule tunes itself to each part of the day. `Super + Ctrl + Alt + h/l` or `← / →` step it by 5; it also appears as an `AI CHIME` slider inside the `fecavmi.audio` bar panel (`Super + Ctrl + A`). `ai-sound-notify` and `ai-sound-preview` apply it (`pw-play`, `paplay`, `mpv`); Waymux's own playback does not. |
| `chime-at-breakpoint` | Emit an auditory chime when a debugger or background pipeline hits a breakpoint. |
| `hypr-border` / `hypr-anim` | Live interactive Hyprland border gradient (`wm -o borders`) and window animation curve (`wm -o animations`) switchers. |
| `glassy-tune` | Live opacity and blur tuner for the Custom Glassy window mode (`wm --config glassy.toml`); see [Custom Glassy](desktop/hyprland-aesthetics-and-performance.md#6-custom-glassy). |
| `stow-it <path> [package]` | Adopt an existing file or dir into the dotfiles repo and stow it. Resolves the real path, moves it under `~/.dotfiles/main/<package>/...`, and runs `stow.sh -a <package>`. |
| `stow-relink [--list]` | Restore stow symlinks that an app saved over with a plain file (atomic writes), first copying its content into the repo file, so the change shows as a `git diff`. Watches `~/.config/omarchy/shell.json`, which Omarchy's shell rewrites on every bar change from the UI or `omarchy bar`; runs by itself through `stow-relink.path`. Add a path to `WATCHED` in the script and a `PathChanged=` line in the unit to watch more. |
| `battery-threshold [show\|set <pct>\|reset\|calibrate]` | Show or set the battery charge limit; `set 80` is Omarchy's limit (`omarchy-battery-charge-limit`), the recommended one (`battery` package). |
| `perf-toggle` | Toggle CPU energy performance profile between performance, balanced, and power-saver (`battery` package). |
| `omarchy-clean [reset\|status\|remove]` | Keep a stock Omarchy test user (`omarchy` by default) created exactly like the installer does (`useradd -m` from `/etc/skel` + `omarchy-provision-user --first-install`), with no dotfiles. Run `reset` after every `omarchy update`, then log out and sign in as that user to try new defaults. `OMARCHY_CLEAN_USER` / `OMARCHY_CLEAN_GROUPS` (default `wheel`, `""` for no sudo). |
| `battery-health` | Display battery health stats, current capacity, and cycle count (`battery` package). |
| `gpucheck [--fix] [--watch]` | NVIDIA / Intel GPU, driver, and energy-performance diagnostics. |
| `gpu-toggle` | Switch between NVIDIA dedicated and Intel integrated GPU via EnvyControl. Requires sudo and a reboot. |
| `killothers [--dry-run] [--force] [--signal SIGNAL]` | Kill processes owned by *other* users while preserving the current user's session. |
| `memtop [--kill] [--report] [--watch] [--top N]` | Interactive memory analyzer and process killer. |

## Zsh Shell Helpers

Defined in [`zsh/.zsh/utils/functions.zsh`](../zsh/.zsh/utils/functions.zsh):

| Command / Function | Purpose |
|-------------------|---------|
| `j [query]` / `ji` | **Waymaker Frecency Jump**: Fast directory jump (`j`) or interactive tree picker (`ji` / `wm -o jump`) backed by `wm_smart_chpwd`. |
| `ptl` / `ptg` / `pt` | **Polymorphic Copy (`pasteto`)**: Copy files using local directory picker (`ptl`), global frecency picker (`ptg`), or bidirectional Smart Flow (`pt`). |
| `mtl` / `mtg` / `mt` | **Polymorphic Move (`moveto`)**: Move files using local directory picker (`mtl`), global frecency picker (`mtg`), or bidirectional Smart Flow (`mt`). |
| `killport <port>` | Find and terminate any process or Docker container listening on specified TCP port (e.g. `killport 3000`). |
| `dotadd <package> [files...]` | Copy file(s) into `~/.dotfiles/main/<package>/` with correct stow structure and trigger restow automatically. |
| `wtr [old-name] <new-name>` | Rename a git worktree directory and its branch atomically. |
| `wtj` | Interactively select and jump (`cd`) into a Git Worktree via Waymaker (`wm -o wt`). |
| `bd <parent-dir>` | Jump directly to an ancestor directory by name without counting `cd ../..` levels. |
| `ai-fix [note]` | **360° AI Error Dispatch**: Captures last command, exit code, terminal scrollback (45 lines), active Git branch/worktree, `git status`, and recent uncommitted `git diff`, dispatching directly to `opencode`, `agy`, or `claude`. |

## Waymaker Presets (`wm -o <preset>`)

Specialized TUI pickers configured in [`waymaker/.config/waymaker/presets/`](../waymaker/.config/waymaker/presets/) and [`awt/.config/waymaker/presets/`](../awt/.config/waymaker/presets/):
* `wm -o jump` — Interactive directory & file navigation with frecency, bookmarks, and File Manager (`nav_mode`).
* `wm -o workspace` — Workspace file explorer with native Markdown, Mermaid diagram, and image rendering (`Prefix + e`).
* `wm -o scrollback-picker` — Extrakto-style token, command, path, and URL extractor from Tmux scrollback (`Prefix + y`).
* `wm -o rg` — Live full-text ripgrep search with line-synced `bat` preview (`Prefix + /`).
* `wm -o pr` — Interactive GitHub Pull Request browser and worktree checkout (`Prefix + P`).
* `wm -o awt` — Agent Worktree Manager dashboard with 3-tab live Git previews (`Prefix + g` / `awp`).
* `wm -o keybindings` — Interactive dotfiles keybindings & workflow HUD (`Prefix + ?`).
* `wm -o ftb` — High-performance multi-column tab completion for `fzf-tab` (`wm-ftb`).
* `wm -o kill` — Interactive TCP listening port & process terminator (`Enter` for SIGTERM, `Ctrl+X` for SIGKILL).
* `wm -o memory` — AI memory, `AGENTS.md`, and project rules explorer.
* `wm -o borders` / `hypr-border` — Interactive Hyprland border gradient switcher with real-time live preview (`SUPER + ALT + B`).
* `wm -o animations` / `hypr-anim` — Interactive Hyprland window animation switcher (`SUPER + SHIFT + A`).
* `glassy-tune` (preset `glassy`) — Live Custom Glassy opacity and blur tuner.
* `wm -o sounds` / `ai-sound-switcher` — Waymux per-event audio alert switcher (primary UI lives inside the `fecavmi.audio` bar panel via `Super + Ctrl + Shift + S`, with terminal TUI fallback).
* `wm -o backgrounds` — Interactive Omarchy wallpaper switcher.
* `wm -o starship-presets` / `omarchy-starship-preset` — Interactive Starship prompt preset & Omarchy theme switcher (presets listed first, hot-reloading preview).

See [waymaker-presets.md](shell/waymaker-presets.md) for full documentation.

## Hardware & Keyboard Ergonomics (Home Row Optimization)

* **Caps Lock Mapping**: Dual-function key — **`Esc` on tap** (instant Normal Mode in Neovim/Zsh) and **`Ctrl` on hold** (Home Row anchor at position `(0, 0)`).
* **Biomechanics / KLM Cost ($H = 0$)**: Because the left pinky rests on the Home Row, chords like `Ctrl+Space` (Tmux Prefix), `Ctrl+G` (Lazygitrs), `Ctrl+F` (Waymaker Jump), and `Ctrl+N` (Waymaker Branch Completion) execute in under 50ms with zero wrist abduction.

## Stow management

Run from `~/.dotfiles/main`:

```bash
./stow.sh                 # sync: show unstowed packages, prompt to stow
./stow.sh -s              # list currently stowed packages (from stow-lock.json)
./stow.sh -n              # dry run — report what would change
./stow.sh <pkg>           # stow a single package
./stow.sh -r <pkg>        # restow (refresh symlinks) a single package
./stow.sh -a <pkg>        # adopt existing files in $HOME into the repo
./stow.sh -d <pkg>        # unstow (remove symlinks)
```

`stow-lock.json` is generated state — never edit it manually.

## Refreshing Hyprland

After editing `~/.config/hypr/*.conf`, apply the change without restarting the session:

```bash
omarchy-refresh-hyprland       # overwrite ~/.config/hypr/* with Omarchy defaults, then reload
omarchy-restart-hyprctl        # just `hyprctl reload` — re-reads the existing config files
omarchy-refresh-config <rel>   # copy one file from ~/.local/share/omarchy/config/... to ~/.config/...
```

For a single edited file you can also just point `hyprctl` at it:

```bash
hyprctl reload
```

The `theme-set` hook (see [system-theme.md](theme/system-theme.md)) already calls
`omarchy-restart-hyprctl` after a theme swap, so you don't need to do this manually on theme
changes.

## Restarting other components

Omarchy ships focused restart helpers — useful after editing a config or when something wedges:

```bash
omarchy-restart-waybar
omarchy-restart-mako
omarchy-restart-fuzzel
omarchy-restart-walker
omarchy-restart-terminal         # signals the running terminal emulator to reload
omarchy-restart-tmux             # reload tmux config across running sessions
omarchy-restart-hypridle
omarchy-restart-hyprlock
omarchy-restart-hyprsunset
omarchy-restart-swayosd
omarchy-restart-btop
omarchy-restart-opencode
omarchy-restart-pipewire
omarchy-restart-bluetooth
omarchy-restart-wifi
omarchy-restart-trackpad
omarchy-restart-xcompose
```

## Hyprland monitor / window helpers

```bash
omarchy-hyprland-monitor-focused
omarchy-hyprland-monitor-internal
omarchy-hyprland-monitor-scaling-cycle
omarchy-hyprland-monitor-watch
omarchy-hyprland-toggle                       # enable/disable Hyprland monitor handling
omarchy-hyprland-window-pop
omarchy-hyprland-window-gaps-toggle
omarchy-hyprland-window-single-square-aspect-toggle
omarchy-hyprland-workspace-layout-toggle
omarchy-hyprland-active-window-transparency-toggle
omarchy-hyprland-window-close-all
```

## Theme commands

See [system-theme.md](theme/system-theme.md) for the full theme system. Quick reference:

```bash
omarchy-theme-list                # available themes
omarchy-theme-current             # active theme name
omarchy-theme-set <name>          # switch theme
omarchy-theme-refresh             # re-render current theme
omarchy-theme-bg-set <path>       # set wallpaper for current theme
omarchy-theme-bg-next             # next built-in wallpaper
```

## Hardware / system helpers

```bash
omarchy-capture-screenshot            # screenshot utility
omarchy-capture-screenrecording       # screen recording utility
omarchy-screensaver
omarchy-audio-output-switch         # switch audio output device
omarchy-audio-input-mute            # mute mic (variant per hardware)
omarchy-brightness-display       # display brightness control
omarchy-brightness-keyboard       # keyboard backlight
omarchy-battery-status           # battery info / present / remaining / capacity
omarchy-hibernation-available / omarchy-hibernation-setup / omarchy-hibernation-remove
omarchy-font-list / omarchy-font-set / omarchy-font-current
omarchy-emoji-picker
```

Discover all of them with `ls ~/.local/share/omarchy/bin/` (248+ scripts) or run any command with
`-h` / `--help` for usage.

## Adding a new helper

1. Drop a script under `~/.dotfiles/main/utils/.local/bin/<name>` (or the right stow package for
   the file path).
2. Make it executable: `chmod +x utils/.local/bin/<name>`.
3. Run `./stow.sh -r utils` to refresh the symlink into `~/.local/bin/`.