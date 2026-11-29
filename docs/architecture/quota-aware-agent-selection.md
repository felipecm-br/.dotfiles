# Quota-Aware Agent Selection (`ai-quota` / `ai-launch`)

New Tmux sessions opened from the session picker (`Prefix + s`) no longer hard-code `agy`. Waymaker runs `startup_command = "ai-launch"`, which opens a **CLI × model menu** with live quota on every row. Quota informs the choice; it never makes it. `r` skips the menu and starts the recommendation, and `a` / `A` / `c` start one CLI directly.

The quota engine is `waymux quota` (Claude Code built in, other agents from providers); `ai-quota` is the wrapper the rest of this page calls, and the Antigravity half is the private provider `ai-quota-agy`.
## Picker keys (nav mode: `Esc` from the filter first)

| Key | Action |
| --- | --- |
| `Enter` | Existing session: switch. **New** session: the launch menu (below) opens **inside the popup** first, then the session starts with that pick; `Esc` returns to the picker |
| `r` | Connect + the recommended agent **and model**, no menu (`ai-launch --auto`) |
| `a` | Connect + Antigravity (`agy`) |
| `A` | Connect + Antigravity secondary account (`agyy`) |
| `c` / `C` | Connect + Claude Code (`claude`) |
| `u` | Visual quota & burn telemetry dashboard (`ai-quota --visual`), any key returns to the picker |
| `s` / `w` / `Ctrl+S` | Switch to Cockpit (`c` moved to Claude; Cockpit keeps its other aliases) |

The picker arms the pick with `ai-launch --next <agent> [args]` (valid for 30 s, consumed by the new session's `startup_command`), so the model chosen in the popup reaches the session. A session counts as new only when it is not running (by name or path) and has no `[[session]]` entry in `session.toml`; the others keep their own behaviour and the arm is removed after 10 s.

When `r`, `a`, `A` or `c` targets a session that **already exists**, the picker switches to it and opens the agent in a new window. Without this, nothing would launch, because `startup_command` only runs on session creation.

## Launch menu (`ai-launch`)

One row per CLI × model family, in a **fixed order** so positions stay learnable: Claude Code (Fable, Opus, Sonnet, Haiku), then each Antigravity account with one row per family from `agy models` (cached daily in `~/.local/state/ai-quota/agy-models.tsv`, effort `-medium`), then Devin's and Codex's models (from [`ai-launch-models`](../../utils/.local/bin/ai-launch-models): the families in `$AI_LAUNCH_DEVIN_FAMILIES`, default `swe-1.6-slow`, the only model Devin's free plan starts (every other one exits with "Upgrade to Pro to access this model"; on Pro, list e.g. `claude-opus-5.5 claude-sonnet-5.5 gpt-6-luna gemini-4-argon swe-2`), from `devin models` cached daily in `~/.local/state/ai-quota/devin-models.txt`; every visible model of `codex debug models`, by Codex's own priority). Only CLIs installed on the machine get rows, so the same menu works on a PC that has Devin or Codex but no `agy`. Devin and Codex have no quota telemetry (`no quota data`), so they are starred only when no Claude or Antigravity row exists. Each row shows a relative cost tier (`$` … `$$$$`) and its quota:

- Claude rows: 5h · 7d used (one shared pool), colored by the Claude level.
- Antigravity rows: percent **used** of the row's 5h group paired with its family's 7d weekly usage (`5h% · 7d <weekly>%`, plus reset time when non-zero) across Claude & GPT, Gemini Flash, Gemini 4 Neon, Gemini 4 Carbon, Gemini 4 Hydrogen, and Gemini 4 Argon; the Orchestrator models draw from the group of the model they run (Neon, Carbon, Argon).

The cursor starts on the recommended row (`⠛` superscript shoulder on the left of the agent icon), so `Enter` `Enter` from the session picker launches the smart pick in two keystrokes. Typing filters and jumps to the best match (`QueryChange → Pos(0)`), for example `son` → Claude Sonnet or `² flash` → secondary account Flash. Red rows stay selectable: starting Claude at 95% to work on a cheaper model is a valid choice. Where `ai-jail` can run, the Claude rows (`Claude Code 󰌾`) start Claude inside `ai-jail` with permission prompts on (`ai-launch jail-claude-ask`), so the project directory is the blast radius while held approvals and the phone page keep working; `--auto` does the same. After the plain rows, `Claude YOLO` (lock icon) runs the recommended Claude model jailed with prompts off (`ai-launch jail-claude`, `ai-memory run --true-yolo`), and `Claude Host` runs it unjailed, for work that needs SSH, Docker or the open web (the jail filters egress). For Antigravity (`agy`), `ai-jail` ≥ 3.7.0 allows the Google Antigravity API/OAuth hosts under deny-by-default filtered egress, so the menu also adds opt-in `Antigravity 󰌾` (`ai-launch jail-agy-ask`, prompts on) and `Antigravity YOLO` (`ai-launch jail-agy`, `ai-memory run --yolo agy`) rows; setting `AI_LAUNCH_JAIL_AGY=1` promotes every `Antigravity` row to jailed by default and adds `Antigravity Host` (kept opt-in by default because the primary `agy` login lives in the host keyring, which stays isolated inside the jail until you sign in once to `~/.gemini/antigravity-cli/antigravity-oauth-token`). `AI_LAUNCH_JAIL=0` brings back the unjailed Claude rows and disables default Antigravity jailing. The jail maps the stowed `~/.claude/settings.json` link's target read-only at its own path (and for Antigravity, maps stowed `~/.gemini/antigravity-cli` read-write and `~/.gemini/hooks`, `hooks.json`, `skills.json` and `~/.agents/skills` read-only via `pin_agy()`), so both harnesses keep their hooks and permission rules inside it; `ai-launch` warns in red when `~/.claude/settings.json` has been replaced by a plain file, since `~/.claude` stays writable inside the jail. Inside tmux, a jailed row also keeps the agent under waymux supervision with a hook token scoped to its own pane (`waymux hook-token`, passed with `--env`, daemon port forwarded; see [the benchmark §2.3](state-of-the-art-terminal-agent-workflow.md#23-open-finding-host-side-git-in-agent-writable-repositories)); ai-memory hooks still reach the host daemon through the global `forward_ports` (see [ai-jail-memory-guide-en.md](../articles/ai-jail-memory-guide-en.md)). Inside the dotfiles repo, or without `ai-jail`, the Claude and Antigravity rows are plain and there are no jailed/YOLO rows, because ai-jail refuses a global `~/.ai-jail` that lives inside the project; `ai-launch jail-claude[-ask]` and `jail-agy[-ask]` there print a warning and start the plain host CLI with prompts on. The last row, `Shell`, starts a plain terminal without an agent. `Esc` closes the menu: in the session picker it returns to the picker, so nothing is created until a row is chosen; in a bare `ai-launch` it leaves a plain shell (footer `Esc Shell`). Under `--pick` (the popups) the caller closes instead, so `ai-launch-pick.toml` is layered over the preset and the footer reads `Esc Close`.

### Effort gauge (`Ctrl + H` / `Ctrl + L`)

The effort of the agent under the cursor sits in the footer, right after its key, as a gauge that follows the cursor:

```text
 Enter Launch │ C-h/l Effort ━━●── high   │ ⠛ Recommended │ type Filter │ Esc Shell
```

- **Keys**: `Ctrl + H` / `Ctrl + L` (CapsLock held + `h` / `l`, home row) or `←` / `→` step it one level and stop at the ends. Plain `h` / `l` would eat the letters of a filter (`haiku`, `flash`), so they stay text.
- **Reading it**: `━` up to the level, `●` on it, `─` above it, then the level's name, in fixed width and colored along a thermal compute scale (`none` `darkgray`, `low` `blue`, `medium` `green`, `high` `yellow`, `xhigh` `#fab387` orange, `max` `red`, `ultra` `magenta` violet): an agent with three levels is padded to six, so the items after it never move as the cursor goes up and down, and stepping the level is visible in peripheral vision without looking away from the model list. The gauge sits in the footer, like the effort line Claude Code and Antigravity draw under their own model lists, so it reads as a control and never crowds the rows.
- **Levels**: each row's own. Claude Code `low` … `max` with `--effort <level>`; Codex the levels `codex debug models` gives each model (GPT-5.6-Terra up to `ultra`), with `-c model_reasoning_effort=<level>` (Codex has no `--effort` flag); Antigravity `low` / `medium` / `high` and Devin the levels its model ids carry (`none` … `max` for GPT, `medium` / `high` / `max` for SWE-2), each started with that model id (`--model gemini-4-argon-high`, `--model swe-2-max`) from the `efforts` of the launch rows that `ai-quota-agy` and `ai-launch-models` build. Antigravity GPT-OSS has a single model and shows an empty track and `none`. The track is six cells, the longest scale, so shorter ones pad and the footer keeps its width.
- **Default**: the gauge opens on the level the agent would use anyway (Claude's per-model `effortLevel`, Codex's `model_reasoning_effort` when the model has it, the `-medium` Antigravity and Devin rows). An untouched gauge adds nothing to the start command; a stepped one applies to whichever row `Enter` picks, as long as that agent has the level.
- **Mechanics**: the preset binds call `waymux launch --effort <-1|0|1> {}` through Waymaker's `Transform`, which prints `SetStyledFooter(…)`; one step costs about 2 ms. [`tests/ai_effort_gauge.test.sh`](../../tests/ai_effort_gauge.test.sh) drives it with fixed rows.

Recommended model: Claude green → Opus, yellow → Sonnet, red → Haiku. Antigravity → its default model while that group has quota, otherwise the group with the most quota left (Claude & GPT → Sonnet row, Gemini Flash → Flash row, Gemini 4 Neon → Neon row, Gemini 4 Argon → Argon row). Since Antigravity 1.5.13 the default is `gemini-4-neon-high`.

Only the session picker popup carries quota in its title, and only one token: `⚡ → <icon>`, the agent a new session launches, colored by its level (green · yellow · red · gray for unknown; Tmux ANSI names, so they follow the Omarchy theme). Every other quota popup keeps a pure glyph title because its body already shows the numbers (the launch menu rows, the `Prefix + u` gauges). The full badge string stays available as `ai-quota --badge` for scripts:

- Claude: 5h% · 7d% used, `↗` when burning ≥ 1 %/h, `×N` live sessions.
- Antigravity: `C<n> G<n> N<n> A<n> W<n>%` = percent **used** for the Claude & GPT group, Gemini Flash, Gemini 4 Neon, Gemini 4 Argon and the Gemini 7d weekly pool (from the API; Hydrogen, Carbon and Claude/GPT 7d stay out of the badge), `⏳HH:MM` when every group is out; without a valid token, `~N%` of learned capacity or `Np` (prompts in the last 5h).
- `→` shows the recommended agent (the `⠛` row in the menu, and what `r` starts).

`ai-quota --badge-min` prints that one colored glyph. It is cached in `~/.local/state/ai-quota/badge-min` and kept fresh by the refresh timer below, so the popup opens without waiting on telemetry. It is recomputed inline only when absent or older than an hour (about 90 ms).

### Periodic refresh (no waiting in the popups)

The slow part of a cold read is the Antigravity API (about 0.5 s per account, 1 s or more on a cold connection). It is taken off the popup path in two layers:

1. **Timer.** [`ai-quota-refresh.timer`](../../utils/.config/systemd/user/ai-quota-refresh.timer) runs `ai-quota --refresh` every 2 minutes (and 1 minute after login). It forces a read of both accounts, then rewrites the badge cache. `.shell/install/packages/ai-quota.zsh` enables it; `systemctl --user list-timers ai-quota-refresh.timer` shows the schedule.
2. **Stale-while-revalidate.** A reader that finds a cached Antigravity answer older than 60 s but younger than `AI_QUOTA_MAX_STALE` (default 900 s) uses it immediately and starts `ai-quota --refresh` in the background. Reset times in the cache are absolute, so stale data stays correct apart from the percentages. Only an answer older than 15 minutes (for example right after the laptop wakes) is fetched inline.

`--refresh` is serialised with a lock (`refresh.lock`), so overlapping timers and reader-spawned refreshes never stack. The Claude side needs no polling: Claude Code pushes its rate limits into the statusLine as it works.

## Data sources

| Agent | Signal | Source |
| --- | --- | --- |
| `claude` | Real 5h / 7d utilization + reset time | `rate_limits` in the Claude Code statusLine JSON, recorded by `ai-quota statusline` |
| `claude` | Burn rate (%/h) | Slope of samples in the current 5h window over the last 60 min |
| `claude` | Sessions (live / active) | `~/.claude/sessions/<pid>.json` with a live `claude` PID / sessions prompted in the last 30 min |
| `agy`, `agyy` | Percent used + reset per 5h group: Claude & GPT (max over `claude-*`, `gpt-oss*`), Gemini Flash (`tieredModelIds.flash`), Gemini 4 Neon (`gemini-4-neon*`), Gemini 4 Carbon (`gemini-4-carbon*`, hidden in popup), Gemini 4 Hydrogen (`gemini-4-hydrogen-<level>`), Gemini 4 Argon (`gemini-4-argon*`), and the pro tier (`.pro` when distinct from Flash); plus 7d weekly pools (`Gemini 7d`, `Claude/GPT 7d`, `window: 604800` for even-spend pace) | `fetchAvailableModels` + `retrieveUserQuotaSummary` (`100 - remainingFraction × 100`, `resetTime`; a model or bucket with a reset but no fraction is at 100% used), cached 60 s in `~/.local/state/ai-quota/agy-models-<profile>.json` |
| `agy`, `agyy` | Fallback without a token: exhausted until + window (5h / 7d) | `RESOURCE_EXHAUSTED … Resets in XhYmZs` lines in `antigravity-cli/log/cli-*.log` |
| `agy`, `agyy` | Learned 5h capacity | Prompts between `reset − 5h` and the 429 of the last 5h cap hit |
| `agy`, `agyy` | Sessions | Top-level `agy-bin` processes, split by profile `HOME` |

Claude's figures are server-reported through the statusLine. For Antigravity, the provider [`ai-quota-agy`](../../utils/.local/bin/ai-quota-agy) calls the same endpoints the agy CLI and `ai-usagebar` use: `loadCodeAssist` once per profile (the project id is cached in `agy-project-<profile>`), `fetchAvailableModels` (5h per-model buckets), and `retrieveUserQuotaSummary` (7d weekly buckets for Gemini and Claude/GPT). The token is the profile's own: its token file, or the keyring entry (`secret-tool lookup service gemini`) only when that entry's account matches the profile's file. It is passed to `curl` on stdin, never on the command line, and the functions that hold it run in a subshell with xtrace off, so `bash -x ai-quota-agy` cannot print it. `ai-quota-agy` never refreshes OAuth tokens itself; on a forced refresh (`--refresh`, run by the 2-minute timer or `r` in the popup), if a profile with a saved `refresh_token` has a lapsed access token, it invokes the official `agy models` binary under that profile's `HOME` (with `DBUS_SESSION_BUS_ADDRESS=unix:path=/dev/null` for `agyy`, throttled to at most once every 10 minutes) so `agy` renews its own token. With no valid token, the log heuristic applies (`~`). The statusLine path (`--line`) never calls the API. `AI_QUOTA_NO_API=1` keeps everything local.

`fetchAvailableModels` filters out `gemini-4-argon-*` and `retrieveUserQuotaSummary` omits the `Gemini Models` group unless the HTTP `User-Agent` header identifies a recent CLI build with a changelist (`cl=...`). `ai-quota-agy` sends `User-Agent: antigravity/cli/2.0 (aidev_client; cl=9999999999)`, so both endpoints return the full Gemini 4 model quotas and both 7d weekly pools alongside Claude/GPT and Gemini Flash.

## Model

For Claude, with `five` / `seven` = used %, `h` = hours to the 5h reset (≤ 5):

```text
per_session = burn / active_sessions        (fallback: AI_QUOTA_SESSION_RATE, default 10 %/h)
burn_new    = burn + per_session             (cost of launching one more session)
projected   = five + burn_new × h
week_pace   = seven / (elapsed_week_fraction × 100)   (1.0 = on budget)
```

| Level | Claude | Antigravity |
| --- | --- | --- |
| `red` | ≥ 90% used (5h or 7d), or full in < 30 min at the measured burn | Every group ≥ 90% used (API), or est. ≥ 90% of learned capacity / active 429 reset in the future (logs) |
| `yellow` | 70%–89% used (5h or 7d), projected ≥ 90% (measured burn only), or pace ≥ 1.25× with 7d ≥ 40% | The default model's group ≥ 70% used or any usable group in 70%–89% used (API; when the default is ≥ 90% the report suggests `--model gemini-3.8-flash-high`), or est. 70%–89% of learned capacity (logs) |
| `green` | 0%–69% used | 0%–69% used |
| `unknown` | no statusLine sample yet | no valid token and no cap hit observed yet |

Projections only change the level once a burn rate has been **measured** (≥ 2 samples, ≥ 5 min apart, in the current window). The fallback session rate only feeds the `+1 session` estimate in the report, so an assumption never pushes you off your preferred agent.

Selection walks `AI_AGENT_PREFERENCE` (default `claude agy agyy`) and picks the first `green`/`unknown`, then the first `yellow`, then the `red` agent with the earliest reset. With `--auto`, `ai-launch` prints the chosen row (dim) before starting the agent.

To hide an inactive or unpaid CLI from the launch menu and exclude it from recommendations (each account id — `claude`, `agy`, `agyy`, `codex`, `devin` — is independent), list it in `AI_LAUNCH_DISABLE` (space-separated) or in the machine-local file `~/.config/ai-quota/disable` (one id per line, `#` comments ignored). Setting `AI_LAUNCH_DISABLE=""` overrides the file for a single command.

## Precedence in `ai-launch`

1. Explicit argument: `ai-launch claude --model sonnet`, `ai-launch --auto`, `ai-launch --menu`
2. One-shot picker choice (`ai-launch --next <agent|auto>`, valid for 30 s, consumed on use)
3. `AI_LAUNCH_AGENT` = `claude` | `agy` | `agyy` | `devin` | `codex` | `auto` | `menu` (pin a default). `AI_AGENT` is deliberately ignored: Claude Code sets it to its own identity marker.
4. The menu, or `auto` when there is no terminal (scripts, pipes)

`ai-launch --peek` prints what would start (`<agent> [args]` or `menu`) without starting it. `ai-launch --pick` shows the menu and prints the chosen `<agent> [args]` without starting it; it backs the standalone popup below.

## In-place model / effort switch (`ai-switch`, `Prefix + A`)

`ai-launch` picks the model when an agent starts; [`ai-switch`](../../utils/.local/bin/ai-switch) changes it **while the agent runs**, without a new window. `Prefix + A` opens [`ai-switch-popup.sh`](../../tmux/.config/tmux/ai-switch-popup.sh) over the current pane, titled with the agent icon and current model, and the pick is typed into that agent as its own slash command, so scrollback and conversation stay:

| Agent | Rows | Typed |
|---|---|---|
| Claude Code | Fable, Opus, Sonnet, Haiku; effort on the footer gauge (`Ctrl + H` / `Ctrl + L`, opening on the current level) | `/model <alias>`, then `/effort <level>` when the gauge moved |
| Antigravity | Model families (same cache as the launch menu) · effort `low` / `medium` / `high` of the current family, where `agy models` lists it | `/model <family>-<level>` (Antigravity has no `/effort`: the effort is part of the model id, and a model switch keeps the current effort) |
| Devin | The launch menu's families (`$AI_LAUNCH_DEVIN_FAMILIES`), effort on the gauge from the model ids; before the first `devin models` cache, Opus, Sonnet, Codex, Fusion | `/model <id>` (`/model swe-2-max`: the effort is part of the id) |
| Codex | Its listed models (`codex debug models`), effort on the gauge with each model's own levels; without them, one row for Codex's own picker | `/model <slug> --reasoning=<level>` (this session only) |

Codex and Devin rows come from [`ai-switch-rows`](../../utils/.local/bin/ai-switch-rows), the switch's rows hook (it hands Antigravity to `ai-switch-agy`), built from the same `ai-launch-models` list as the launch menu. Their current model and effort come from the bottom of the pane (Codex `GPT-5.6-Terra high · …`, Devin `Claude Opus 5.5 High`), and a model row types that effort when the model has it, so switching model alone keeps the effort.

`⠛` (upper $2\times2$ Braille superscript shoulder on the left of the row icon) marks the current Claude model (read from its status line) and effort (the transient `/effort` badge, else the per-model level Claude saves in `settings.json`), and the current Antigravity model and effort (read from its footer, `Gemini 4 Argon · high`); the cursor starts on the current model. The agent is found from the pane's foreground command, else the first agent process in its session (Claude under `ai-jail` / `ai-memory run`, `agy-bin` under the wrapper).

A half-typed prompt is never submitted: when text that is not a dim placeholder follows the prompt marker (`❯`, `›`, `>`), [`ai-prompt`](../../utils/.local/bin/ai-prompt) takes the exact draft out through the agent's external-editor hook, the switch runs, and the draft is put back (Codex: after its picker, with `Ctrl + S`). Agents started before `$VISUAL=ai-prompt` was set get a status-line message instead. The same tool backs `Prefix + v` (draft in a Neovim popup) and `Ctrl + S` (draft stash for any `/command`); see [utils](../utils.md). Claude Code's `/model` and `/effort` also save the pick as the default for new sessions; `ai-launch` always passes `--model`, so sessions started from the launcher are unaffected. `ai-switch sonnet` / `ai-switch high` switch without the menu (Claude's effort levels stay valid choices there, and `auto` is reached only that way), `ai-switch --peek` prints the rows.

## Usage-limit failover (`ai-failover`, `Prefix + F`)

`ai-launch` ranks agents when one starts; [`ai-failover`](../../utils/.local/bin/ai-failover) acts when a running agent hits its limit mid-task, which Orca and T3 Code now handle on their own (§1 of the [benchmark](state-of-the-art-terminal-agent-workflow.md)).

1. **Signal.** Claude Code fires `StopFailure` instead of `Stop` when an API error ends a turn. The `StopFailure` hook in [`claude/.claude/settings.json`](../../claude/.claude/settings.json) runs `waymux hook tmux StopFailure`, which sets the pane to `error` with the reason `usage limit` (for `error: rate_limit`) or `API error: <name>`. The pane turns red in the status bar, the Cockpit and the phone page, and `Prefix + j` brings you to it. (Needs `waymux` 0.9.0 or later; older builds ignore the event.)
2. **Pick.** `Prefix + F` runs `ai-failover -t <pane>`: it reads the pane's agent (`ai-switch --agent`), removes that agent's family from the preference (`WAYMUX_QUOTA_PREFERENCE`, default `claude agy agyy`; Claude covers the jailed rows, `agy` covers `agyy`), and takes `ai-launch --peek --auto` over what remains. Claude limited → Antigravity, which also runs Claude models on its own quota; Antigravity limited → Claude. It refuses, with a status-line message, when nothing else is in the preference, nothing has quota, or only the limited family does.
3. **Continue.** The pick starts in a new window right after the limited one, in the pane's directory, as `ai-launch <pick>` with `AI_LAUNCH_CONTINUE=1`. [`ai-launch-exec`](../../utils/.local/bin/ai-launch-exec) then runs it as `ai-memory run --executable <agent> <harness>`, so it continues the [ai-memory](ai-memory-workflow.md) workstream of this checkout (the jailed Claude rows already start that way). The limited window stays: it resumes after the reset, and its scrollback holds the last turn.

`ai-failover --peek` prints `<limited agent>\t<pick>` and starts nothing. Contract test: [`tests/ai_failover.test.sh`](../../tests/ai_failover.test.sh) (private tmux server, stub `ai-launch` and `ai-memory`).

## Standalone popups (`Prefix + a` / `Ctrl + Shift + A` and `Prefix + u`)

[`ai-launch-popup.sh`](../../tmux/.config/tmux/ai-launch-popup.sh) opens the launch menu in a `75% × 60%` tmux popup from any pane, the same shape as the `awt` popup (badge ` 󰚩 `, magenta ephemeral frame, pure glyph title: the menu rows already carry the quota). `Enter` opens the pick in a **new window** of the originating session, rooted at the pane directory; `Esc` closes with no side effect. It works in sessions that already exist, which the session picker cannot do for `startup_command`. `Prefix + o` ([`toggle-ai-split.sh`](../../tmux/.config/tmux/toggle-ai-split.sh)) toggles a 35% right split running `ai-launch --auto` (honoring `$AI_LAUNCH_AGENT` and ignoring Claude Code's `$AI_AGENT` identity marker).

[`ai-quota-popup.sh`](../../tmux/.config/tmux/ai-quota-popup.sh) (`Prefix + u`, pure glyph title ` 󰓅 `, cyan frame, `75% × 60%`) runs `ai-quota --popup` (`waymux quota --popup`), which renders the `--visual` (`-v`) report: 20-cell Stephen Few bullet gauges (`█` actual quota used, `▒` projected 5h burn at reset, `│` cyan elapsed-week budget pace marker, `░` remaining headroom), countdown-first reset columns (`⟳ 1h13m (20:27)`), and `10×30m` 5h prompt activity sparklines (`·▁▂▃▄▅▆▇█`) with `1h/5h` prompt counts folded into each agent's header row across `claude`, `agy`, and `agyy`. The recommended agent carries the same bright-white `⠛` shoulder marker as the launch and switch menus, in a left gutter that stays empty on every other agent (the level word already carries the quota color), and the closing line reads `⠛ Recommended <agent> (<reason>)`. The footer uses the launch menu vocabulary: `Enter Launch │ ⠛ Recommended │ a Models │ r Refresh │ Esc Close`. Inside the popup: `Enter` launches the recommended agent and model in a new window (`ai-launch --auto`), `a` switches in-place to the CLI × model launch menu (`ai-launch --pick`), `r` forces a live refresh (`ai-quota --refresh`), and `u` / `q` / `Esc` dismisses with no side effect.

## Files

- [`utils/.local/bin/ai-quota`](../../utils/.local/bin/ai-quota): thin wrapper for `waymux quota`, which holds the telemetry, model, badges (`--badge`, `--badge-min`), report, visual bullet gauges (`-v` / `--visual`), popup and statusLine recorder; the wrapper keeps the `~/.local/state/ai-quota` state, `AI_AGENT_PREFERENCE` and `AI_QUOTA_SESSION_RATE`, and adds the Antigravity provider
- [`utils/.local/bin/ai-quota-agy`](../../utils/.local/bin/ai-quota-agy): Antigravity provider for `waymux quota` (agy, agyy): `fetchAvailableModels` + `retrieveUserQuotaSummary` per profile with throttled `agy models` token renewal on `--refresh` and 429-log fallback, printed as agent JSON; kept in the dotfiles because it reads an undocumented API with the profile's token
- [`waymux/.config/waymux/config.toml`](../../waymux/.config/waymux/config.toml) `[quota]`: the popup's `Enter` (`ai-launch --auto`) and `a` (`ai-launch --pick`) commands
- [`utils/.config/systemd/user/ai-quota-refresh.timer`](../../utils/.config/systemd/user/ai-quota-refresh.timer) / [`.service`](../../utils/.config/systemd/user/ai-quota-refresh.service): 2-minute cache refresh
- [`tmux/.config/tmux/ai-launch-popup.sh`](../../tmux/.config/tmux/ai-launch-popup.sh): tmux launcher popup (`ai-launch --popup`, i.e. `waymux launch --popup`) (`Prefix + a`, `Ctrl + Shift + A`)
- [`tmux/.config/tmux/ai-quota-popup.sh`](../../tmux/.config/tmux/ai-quota-popup.sh): visual quota & burn telemetry tmux popup (`Prefix + u`)
- [`tmux/.config/tmux/toggle-ai-split.sh`](../../tmux/.config/tmux/toggle-ai-split.sh): 35% right-side AI split pane toggle backed by `ai-launch --auto` (`Prefix + o`)
- [`utils/.local/bin/ai-launch`](../../utils/.local/bin/ai-launch): thin wrapper for `waymux launch` (menu, `--auto`, `--peek`, `--pick`, `--next`, `@ai_launch` tag) used by Waymaker; it adds ai-quota's providers, the presets below, `$AI_LAUNCH_AGENT` and the two hooks
- [`utils/.local/bin/ai-launch-rows`](../../utils/.local/bin/ai-launch-rows): `[launch] rows_filter` hook: the jail rows (`Claude Code 󰌾`, `Claude YOLO`, `Claude Host`, plus opt-in `Antigravity 󰌾` / `Antigravity YOLO`, or promoted default + `Antigravity Host` under `AI_LAUNCH_JAIL_AGY=1`)
- [`utils/.local/bin/ai-launch-exec`](../../utils/.local/bin/ai-launch-exec): `[launch] exec` hook: starts `jail-claude` / `jail-claude-ask` and `jail-agy` / `jail-agy-ask` through ai-jail and ai-memory (hook token, settings/gemini/skills stow pins, settings guard, and `pin_git()` which pins `.git` + common `config`/`hooks` in linked worktrees with `--worktree` and mounts `config`/`hooks` read-only in normal repos), prepends `--no-daemon` to `codex` so each Codex session's hooks report to its own `TMUX_PANE` (`AI_LAUNCH_CODEX_DAEMON=1` opts back into the shared app-server), and starts any other agent through `ai-memory run` when `AI_LAUNCH_CONTINUE=1`
- [`utils/.local/bin/ai-failover`](../../utils/.local/bin/ai-failover): usage-limit failover (`Prefix + F`): the next agent with quota, outside the limited agent's family, in a new window in the same workstream
- [`waymux/.config/waymux/config.toml`](../../waymux/.config/waymux/config.toml) `[launch]`: Claude Code's model rows (`fable`, `opus`, `sonnet`, `haiku`); Antigravity's rows come from `ai-quota-agy` (`launch`)
- [`utils/.local/bin/ai-switch`](../../utils/.local/bin/ai-switch): thin wrapper for `waymux switch` (in-place model / effort switch for the agent in a pane); adds the Antigravity rows, `ai-prompt` as the draft tool and the preset
- [`utils/.local/bin/ai-switch-agy`](../../utils/.local/bin/ai-switch-agy): `[switch] rows_command` hook: Antigravity model families from the `agy models` cache, effort as the family at another level
- [`tmux/.config/tmux/ai-switch-popup.sh`](../../tmux/.config/tmux/ai-switch-popup.sh): `Prefix + A` popup over the current pane (`ai-switch --popup`)
- [`utils/.local/bin/ai-prompt`](../../utils/.local/bin/ai-prompt): agent draft edit popup, stash and restore
- [`waymaker/.config/waymaker/presets/ai-launch.toml`](../../waymaker/.config/waymaker/presets/ai-launch.toml): launch menu preset
- [`waymaker/.config/waymaker/presets/ai-launch-pick.toml`](../../waymaker/.config/waymaker/presets/ai-launch-pick.toml): `--pick` footer overlay (`Esc Close`)
- [`waymaker/.config/waymaker/session.toml`](../../waymaker/.config/waymaker/session.toml): `startup_command = "ai-launch"`
- [`waymaker/.config/waymaker/presets/session-picker.toml`](../../waymaker/.config/waymaker/presets/session-picker-mine.toml): `r` / `a` / `A` / `c` / `u` binds
- [`tmux/.config/tmux/session-picker.sh`](../../tmux/.config/tmux/session-picker.sh): recommended-agent glyph in the title, agent-aware connect
- [`claude/.claude/settings.json`](../../claude/.claude/settings.json): `statusLine` → `ai-quota statusline`
- Agent skill: `agents-skills/.agents/skills/ai-quota/SKILL.md`
