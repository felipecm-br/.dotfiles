#!/usr/bin/env python3
"""
key-telemetry.py — which shortcuts you use, which you never touch, and where a shorter path
existed.

  install          wrap every prefix and root tmux binding (clicks included, scroll and drag
                   left alone) so each press is logged
                   (run from tmux.conf; `set -g @key_telemetry off` disables it)
  report [--days N] usage, unused bindings and faster-path suggestions (default 14 days)
  coach [action]   real-time shortcut coaching notifications (check|shell|status|on|off|snooze|test)

Presses land in $XDG_STATE_HOME/flow/keys.tsv through `waymux keylog`; the Cockpit logs its
own keys the same way. Columns: epoch, context, key, row state, row target, origin window.
"""

import argparse
import collections
import fcntl
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import tomllib
from typing import Any, Dict, List, NamedTuple, Optional, Set, Tuple

STATE_HOME = os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state")
KEYS_TSV = os.path.join(STATE_HOME, "flow", "keys.tsv")
COACH_STATE = os.path.join(STATE_HOME, "flow", "coach.json")
COACH_LOCK = os.path.join(STATE_HOME, "flow", "coach.lock")
TMUX_CONF = os.path.expanduser("~/.config/tmux/tmux.conf")
# Same place as waymux's presets::runtime_dir().
_RUNTIME = os.environ.get("XDG_RUNTIME_DIR")
COCKPIT_TOML = os.path.join(
    os.path.join(_RUNTIME, "waymux") if _RUNTIME else f"/tmp/waymux-{os.getuid()}", "cockpit-picker.toml"
)

# States where the agent waits on you: Prefix + j reaches them without the Cockpit.
WAITING = {"permission", "question", "awaiting_input", "error", "stalled", "hanging", "review"}
GIT_KEYS = {"g", "G", "gg", "ctrl-g", "p", "P", "ctrl-p"}
BIND_RE = re.compile(r"^bind-key\s+((?:-\w\s+)*)-T\s+(\S+)\s+(\S+)\s+(.*)$")
MOUSE_RE = re.compile(r"Mouse|Wheel|DoubleClick|TripleClick")
# Scroll ticks and drag motion fire tens of events a second and carry no habit worth a tip.
SKIP_RE = re.compile(r"Wheel|Drag")
# Where a click landed relative to the focus before it: the clicked pane is the focused one
# (`same`), another pane of the current window (`pane`), or another window (`window`).
CLICK_STATE = "#{?window_active,#{?pane_active,same,pane},window}"


def tmux(*args: str) -> str:
    try:
        return subprocess.run(["tmux", *args], capture_output=True, text=True, timeout=5).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def key_label(token: str) -> str:
    """The key as tmux prints it, made safe for a single-quoted shell word."""
    return token.replace("\\", "").replace("'", "quote").replace('"', "dquote")


# ---------- install ----------


def binding_notes(listing: str) -> Dict[str, str]:
    """Key -> note from `list-keys -N -P ''`: rebinding without -N would drop it from the
    `list-keys -N` reference."""
    notes = {}
    for line in listing.splitlines():
        parts = line.strip().split(None, 1)
        if len(parts) == 2:
            notes[key_label(parts[0])] = parts[1].strip()
    return notes


def wrapped_bindings(listing: str, waymux: str, notes: Optional[Dict[str, str]] = None) -> List[str]:
    """`bind-key` lines that log the press before running the original command, keeping each
    key's note. `waymux` is an absolute path: run-shell uses the tmux server's PATH, which may
    lack ~/.local/bin."""
    notes = notes or {}
    out = []
    for line in listing.splitlines():
        m = BIND_RE.match(line.strip())
        if not m or "keylog" in line:
            continue
        flags, table, key, command = m.groups()
        if SKIP_RE.search(key):
            continue
        # `-t =` is the mouse target; use it only where the original command does, since a
        # failing command in the list would stop the click itself from running.
        mouse_target = bool(MOUSE_RE.search(key)) and "-t =" in command
        target_flag, state = ("-t = ", CLICK_STATE) if mouse_target else ("", "")
        log = (
            f"run-shell -b {target_flag}\"{waymux} keylog tmux '{table}:{key_label(key)}' '{state}' "
            f"'#{{session_name}}:#{{window_index}}'\""
        )
        note = notes.get(key_label(key), "").replace("'", "’")
        note_flag = f"-N '{note}' " if note else ""
        out.append(f"bind-key {flags}{note_flag}-T {table} {key} {log} \\; {command}")
    return out


def supports_keylog(waymux: str) -> bool:
    """An older waymux exits 2 on `keylog`, and tmux would flash that error on every press."""
    try:
        return subprocess.run([waymux, "keylog"], capture_output=True, timeout=5).returncode == 0
    except (OSError, subprocess.TimeoutExpired):
        return False


def install() -> int:
    if tmux("show-options", "-gqv", "@key_telemetry").strip() == "off":
        return 0
    waymux = shutil.which("waymux")
    if not waymux or not supports_keylog(waymux):
        return 0
    lines: List[str] = []
    for table in ("prefix", "root"):
        notes = binding_notes(tmux("list-keys", "-N", "-P", "", "-T", table))
        lines += wrapped_bindings(tmux("list-keys", "-T", table), waymux, notes)
    if not lines:
        return 0
    with tempfile.NamedTemporaryFile("w", suffix=".tmux", delete=False) as f:
        f.write("\n".join(lines) + "\n")
        path = f.name
    try:
        tmux("source-file", path)
    finally:
        os.unlink(path)
    return 0


# ---------- report ----------


class Press(NamedTuple):
    ts: int
    ctx: str
    key: str
    state: str
    target: str
    origin: str


def load_presses(since: int) -> List[Press]:
    presses = []
    try:
        with open(KEYS_TSV, encoding="utf-8", errors="ignore") as f:
            for line in f:
                p = line.rstrip("\n").split("\t")
                if len(p) < 3 or not p[0].isdigit() or int(p[0]) < since:
                    continue
                p += [""] * (6 - len(p))
                presses.append(Press(int(p[0]), p[1], p[2], p[3], p[4], p[5]))
    except OSError:
        pass
    return presses


def tmux_inventory() -> Dict[str, str]:
    """`tmux:<table>:<key>` -> command, without the logging wrapper."""
    inv = {}
    for table in ("prefix", "root"):
        for line in tmux("list-keys", "-T", table).splitlines():
            m = BIND_RE.match(line.strip())
            if not m or SKIP_RE.search(m.group(3)):
                continue
            command = re.sub(r'^run-shell -b (?:-t = )?"[^"]*keylog [^"]*" \\; ', "", m.group(4))
            inv[f"tmux:{table}:{key_label(m.group(3))}"] = command
    return inv


def user_tmux_keys() -> Set[str]:
    """Keys bound in tmux.conf itself (prefix and -n root), as opposed to tmux/plugin defaults."""
    keys = set()
    try:
        text = open(TMUX_CONF, encoding="utf-8").read()
    except OSError:
        return keys
    for line in text.splitlines():
        tokens = line.split()
        if not tokens or tokens[0] not in ("bind", "bind-key"):
            continue
        table, rest = "prefix", iter(tokens[1:])
        for tok in rest:
            if tok == "-T":
                table = next(rest, "")
            elif tok == "-N":
                next(rest, "")
            elif tok == "-n":
                table = "root"
            elif tok.startswith("-") and len(tok) > 1:
                continue
            else:
                keys.add(f"tmux:{table}:{key_label(tok.strip(chr(39) + chr(34)))}")
                break
    return keys


def cockpit_inventory() -> Dict[str, str]:
    """`cockpit:<key>` -> action, from the preset waymux materializes at runtime."""
    inv = {}
    try:
        with open(COCKPIT_TOML, "rb") as f:
            preset = tomllib.load(f)
    except (OSError, tomllib.TOMLDecodeError):
        return inv
    for ctx, binds in (("cockpit", preset.get("ui", {}).get("nav", {}).get("binds", {})),
                       ("cockpit-filter", preset.get("binds", {}))):
        for key, actions in binds.items():
            if key in ("Start", "@reload", ","):
                continue
            actions = actions if isinstance(actions, list) else [actions]
            shown = [a for a in actions if "keylog" not in a]
            inv[f"{ctx}:{key}"] = ", ".join(shown)
    inv["cockpit:enter"] = "Jump to the selected window"
    inv["cockpit:esc"] = "Close the Cockpit"
    return inv


# Cockpit actions by what they do, so aliases (g, G, gg, ctrl-g) count as one habit.
COCKPIT_ACTIONS = [
    ("__LAZYGIT__", "lazygitrs review"),
    ("__PATCH_MODE__", "lazygitrs patch mode"),
    ("__SWITCH_AWT__", "worktrees popup"),
    ("__JUMP_LAST_AGENT__", "jump to last agent"),
    ("__OPEN_PR_CHECKS__", "open PR checks"),
    ("__OPEN_PR__", "open PR"),
    ("__SWITCH_SESSION__", "session picker"),
    ("__SHIP_WORKTREE__", "ship worktree"),
    ("__NEW_WORKTREE__", "new worktree"),
    ("__SWEEP_WORKTREES__", "sweep worktrees"),
    ("__REAP_AGENTS__", "reap stale agents"),
    ("__CREATE_WINDOW__", "new window"),
    ("@reload", "fleet / agents view"),
    ("SwitchPreview", "help"),
    ("review-notes", "send review notes"),
    ("agent-action approve", "approve agent"),
    ("agent-action deny", "deny agent"),
    ("agent-action prompt", "prompt agent"),
    ("window-delete", "close window"),
    (" mute '", "mute window"),
    ("LiveInput", "live input to agent"),
    ("PreviewDown", "scroll preview"),
    ("PreviewUp", "scroll preview"),
    ("ExpandPreview", "resize preview"),
    ("ShrinkPreview", "resize preview"),
    ("FocusFilter", "filter"),
    ("Reload", "refresh"),
]


def action_label(key: str, command: str) -> str:
    """What a binding does, in words: Cockpit actions by name, tmux commands shortened."""
    if key.startswith("cockpit"):
        for needle, label in COCKPIT_ACTIONS:
            if needle in command:
                return label
    home = os.path.expanduser("~")
    if home:
        command = command.replace(home, "~")
    return shorten(command, 48)


def key_name(key: str) -> str:
    """`tmux:prefix:j` -> `Prefix + j`, `cockpit-filter:ctrl-g` -> `Cockpit ctrl-g`."""
    ctx, _, rest = key.partition(":")
    if ctx == "tmux":
        table, _, k = rest.partition(":")
        return f"Prefix + {k}" if table == "prefix" else k
    return f"Cockpit {rest}"


def press_id(p: Press) -> str:
    return f"tmux:{p.key}" if p.ctx == "tmux" else f"{p.ctx}:{p.key}"


def shorten(text: str, width: int = 58) -> str:
    text = re.sub(r"\s+", " ", text).strip()
    return text if len(text) <= width else text[: width - 1] + "…"


def suggestions(presses: List[Press], inventory: Dict[str, str]) -> List[Tuple[int, str]]:
    """(count, advice) for each habit where a shorter path existed."""
    found: List[Tuple[int, str]] = []
    cockpit = [p for p in presses if p.ctx.startswith("cockpit")]

    waiting_jumps = [p for p in cockpit if p.key == "enter" and p.state in WAITING]
    if waiting_jumps:
        found.append((len(waiting_jumps),
                      "Cockpit → Enter on an agent waiting for you: Prefix + j "
                      "goes there in one chord, no list to scan."))

    own_git = [p for p in cockpit if p.key in GIT_KEYS and p.target and p.target == p.origin]
    if own_git:
        found.append((len(own_git),
                      "Cockpit → g on the window you came from: Ctrl + G opens lazygitrs directly."))

    sessions = [p for p in cockpit if p.key in ("s", "ctrl-s")]
    if sessions:
        found.append((len(sessions),
                      "Cockpit → s to reach the session picker: Prefix + s opens it directly."))

    # Cockpit visits that ended in Esc with no other key: a glance at agent state.
    ordered = sorted(presses, key=lambda p: p.ts)
    peeks, opened = 0, False
    for p in ordered:
        if p.ctx == "tmux" and p.key in ("prefix:Space", "prefix:C-Space"):
            opened = True
        elif p.ctx.startswith("cockpit"):
            if opened and p.key == "esc":
                peeks += 1
            opened = False
    if peeks >= 3:
        found.append((peeks,
                      "Cockpit opened and closed with Esc, nothing else: the status bar shows each "
                      "agent's state, and Prefix + j jumps only when one needs you."))

    # The same tmux key pressed 3+ times within 3 s: stepping through windows one by one.
    repeat_ok = {
        k for k, cmd in inventory.items()
        if any(s in cmd for s in ("resize-pane", "select-pane", "display-popup", "-popup.sh", "-picker.sh"))
    }
    runs: collections.Counter = collections.Counter()
    tmux_presses = [p for p in ordered if p.ctx == "tmux"]
    keys_only = [p for p in tmux_presses if not MOUSE_RE.search(p.key)]
    streak = 1
    for prev, cur in zip(keys_only, keys_only[1:]):
        if cur.key == prev.key and cur.ts - prev.ts <= 3:
            streak += 1
            if streak == 3 and f"tmux:{cur.key}" not in repeat_ok:
                runs[cur.key] += 1
        else:
            streak = 1
    for key, n in runs.most_common(3):
        found.append((n,
                      f"{key} pressed 3+ times in a row: Prefix + f (window hints) or the window "
                      "number jumps straight to the target."))

    # Mouse clicks that moved the focus: each one leaves the home row and comes back.
    tab_clicks = [p for p in tmux_presses if p.key.startswith("root:MouseDown1Status") and p.state == "window"]
    if tab_clicks:
        found.append((len(tab_clicks),
                      "Click on a window tab: Prefix + f (home-row hints) or Prefix + <number> "
                      "switches without leaving the keyboard."))
    pane_clicks = [p for p in tmux_presses if p.key == "root:MouseDown1Pane" and p.state == "pane"]
    if pane_clicks:
        found.append((len(pane_clicks),
                      "Click to focus another pane: Ctrl + h/j/k/l moves between panes (and Neovim "
                      "splits) from the home row."))

    since_ts = min(p.ts for p in presses) if presses else int(time.time()) - 14 * 86400
    long_cds = shell_cd_count(since_ts)
    if long_cds >= 5:
        found.append((long_cds,
                      "`cd <path>` typed in the shell: `j <part of the name>` jumps by frecency, "
                      "and Tab on an empty prompt opens the jump picker."))
    quota_cmds = shell_prefix_count(since_ts, "^ai-quota( +-v| +--visual| +--report)?$")
    if quota_cmds >= 3:
        found.append((quota_cmds,
                      "`ai-quota` typed in the shell: Prefix + u opens the visual quota & burn "
                      "telemetry popup from any pane (Enter launches the recommended agent)."))
    launch_cmds = shell_prefix_count(since_ts, "^ai-launch( +--menu)?$")
    if launch_cmds >= 3:
        found.append((launch_cmds,
                      "`ai-launch` typed in the shell: Prefix + a (or Ctrl + Shift + A) opens the "
                      "CLI × model launch menu popup and starts the pick in a new window."))
    checkpoint_cmds = shell_prefix_count(since_ts, "^waymux checkpoint( +(list|ls|diff|restore).*)?$")
    if checkpoint_cmds >= 3:
        found.append((checkpoint_cmds,
                      "`waymux checkpoint` typed in the shell: Prefix + Z lists the pane's turns "
                      "with each diff and restores one behind a confirm."))
    stash_cmds = shell_prefix_count(since_ts, "^ai-prompt( +-t +[^ ]+)? +(list|send|preset|picker).*$")
    if stash_cmds >= 3:
        found.append((stash_cmds,
                      "`ai-prompt list/send/preset` typed in the shell: the Command Palette's "
                      "AI Prompt Stash & Presets puts any stash or preset 0-9 into the pane."))
    failover_cmds = shell_prefix_count(since_ts, "^ai-failover$")
    if failover_cmds >= 3:
        found.append((failover_cmds,
                      "`ai-failover` typed in the shell: Prefix + F continues the pane's agent "
                      "in the next agent with quota, in the same workstream."))
    return sorted(found, reverse=True)


def shell_prefix_count(since: int, pattern: str) -> int:
    """Count matching interactive shell commands in atuin history since `since`."""
    if not shutil.which("atuin"):
        return 0
    after = time.strftime("%Y-%m-%d", time.localtime(since))
    try:
        out = subprocess.run(
            ["atuin", "search", "--after", after, "--format", "{command}", "--limit", "100000", pattern],
            capture_output=True, text=True, timeout=10,
        ).stdout
    except (OSError, subprocess.TimeoutExpired):
        return 0
    rx = re.compile(pattern)
    return sum(1 for line in out.splitlines() if rx.match(line.strip()))


def shell_cd_count(since: int) -> int:
    """`cd` with a real path in atuin history (not `cd`, `cd -`, `cd ..`, `cd ~`)."""
    if not shutil.which("atuin"):
        return 0
    after = time.strftime("%Y-%m-%d", time.localtime(since))
    try:
        out = subprocess.run(
            ["atuin", "search", "--after", after, "--format", "{command}", "--limit", "100000", "^cd "],
            capture_output=True, text=True, timeout=10,
        ).stdout
    except (OSError, subprocess.TimeoutExpired):
        return 0
    return sum(
        1 for line in out.splitlines()
        if line.startswith("cd ") and line[3:].strip() not in ("", "-", "..", "~", "../..")
    )


def report(days: int) -> int:
    since = int(time.time()) - days * 86400
    presses = load_presses(since)
    inventory = {**tmux_inventory(), **cockpit_inventory()}
    print(f"\n  Key telemetry, last {days} days ({len(presses)} presses)\n")
    if not presses:
        print("  No presses logged yet. Telemetry starts when tmux loads key-telemetry.py install")
        print(f"  and the Cockpit runs a waymux with `keylog`. Log: {KEYS_TSV}\n")
        return 0

    counts = collections.Counter(press_id(p) for p in presses)
    user = user_tmux_keys()

    # One row per action: the Cockpit's nav and filter modes and its aliases share a label.
    groups: Dict[Tuple[str, str], List[str]] = collections.defaultdict(list)
    for key, command in inventory.items():
        scope = "tmux" if key.startswith("tmux:") else "cockpit"
        if scope == "tmux" and key not in user:
            continue
        groups[(scope, action_label(key, command))].append(key)
    for key in counts:
        if not any(key in keys for keys in groups.values()):
            groups[("other", action_label(key, inventory.get(key, "")))].append(key)

    def keys_text(keys: List[str]) -> str:
        names = sorted({key_name(k) for k in keys}, key=len)
        return ", ".join(names[:3]) + (" …" if len(names) > 3 else "")

    used = sorted(((sum(counts[k] for k in keys), label, keys) for (_, label), keys in groups.items()
                   if any(k in counts for k in keys)), reverse=True)
    print("  Most used")
    for n, label, keys in used[:15]:
        print(f"    {n:5d}  {keys_text([k for k in keys if k in counts]):30s} {label}")

    unused = sorted((scope, label, keys) for (scope, label), keys in groups.items()
                    if not any(k in counts for k in keys))
    print("\n  Never used (yours: tmux.conf and the Cockpit)")
    for scope, label, keys in unused:
        print(f"           {keys_text(keys):30s} {label}")
    defaults = [k for k in inventory if k.startswith("tmux:") and k not in user and k not in counts]
    if defaults:
        print(f"    + {len(defaults)} tmux and plugin defaults never pressed")

    clicks = [p for p in presses if p.ctx == "tmux" and MOUSE_RE.search(p.key)]
    if clicks:
        moved = sum(1 for p in clicks if p.state in ("pane", "window"))
        print(f"\n  Mouse: {len(clicks)} clicks, {moved} of them to change pane or window")

    tips = suggestions(presses, inventory)
    print("\n  Faster paths")
    if not tips:
        print("    None found: you already take the short path everywhere the rules can see.")
    for n, tip in tips:
        print(f"    {n:5d}× {tip}")
    print()
    return 0


# ---------- real-time coach ----------

DEFAULT_COACH_COOLDOWN = 180
DEFAULT_COACH_MIN_GAP = 20
PEEK_WINDOW_SECS = 600

# Keys whose rapid repeats are intentional (pane navigation, resizing, scrolling, popups).
COACH_REPEAT_OK_KEYS = {
    "prefix:C-h", "prefix:C-j", "prefix:C-k", "prefix:C-l",
    "root:C-h", "root:C-j", "root:C-k", "root:C-l",
    "prefix:Space", "prefix:C-Space", "prefix:Up", "prefix:Down", "prefix:Left", "prefix:Right",
}

SHELL_COACH_RULES: List[Tuple[str, re.Pattern, str, str]] = [
    (
        "shell_quota",
        re.compile(r"^ai-quota(?:\s+(?:-v|--visual|--report))?$"),
        "Shortcut Coach · AI Quota",
        "Typed ai-quota → press Prefix + u from any pane",
    ),
    (
        "shell_launch",
        re.compile(r"^ai-launch(?:\s+--menu)?$"),
        "Shortcut Coach · AI Launch",
        "Typed ai-launch → press Prefix + a (or Ctrl + Shift + A)",
    ),
    (
        "shell_git",
        re.compile(r"^(?:lazygitrs|lg)(?:\s+-d)?$"),
        "Shortcut Coach · Git Review",
        "Typed lazygitrs → press Ctrl + G directly (Dual-Diff)",
    ),
    (
        "shell_checkpoint",
        re.compile(r"^waymux\s+checkpoint(?:\s+(?:list|ls|diff|restore).*)?$"),
        "Shortcut Coach · Checkpoints",
        "Typed waymux checkpoint → press Prefix + Z to inspect or restore turns",
    ),
    (
        "shell_failover",
        re.compile(r"^ai-failover$"),
        "Shortcut Coach · Failover",
        "Typed ai-failover → press Prefix + F (1 chord)",
    ),
    (
        "shell_prompt",
        re.compile(r"^ai-prompt(?:\s+-t\s+\S+)?\s+(?:list|send|preset|picker).*$"),
        "Shortcut Coach · Prompt Stash",
        "Typed ai-prompt → use Ctrl + S (stash) or Prefix + v (edit)",
    ),
]


def _coach_cooldown() -> int:
    try:
        return max(0, int(os.environ.get("KEY_COACH_COOLDOWN", DEFAULT_COACH_COOLDOWN)))
    except ValueError:
        return DEFAULT_COACH_COOLDOWN


def _coach_min_gap(cooldown: int) -> int:
    if "KEY_COACH_MIN_GAP" in os.environ:
        try:
            return max(0, int(os.environ["KEY_COACH_MIN_GAP"]))
        except ValueError:
            pass
    return 0 if cooldown == 0 else min(DEFAULT_COACH_MIN_GAP, cooldown)


def _default_coach_state() -> Dict[str, Any]:
    return {
        "enabled": True,
        "snooze_until": 0,
        "offset": 0,
        "inode": 0,
        "last_notified": {},
        "last_any": 0,
        "cockpit_opened_ts": 0,
        "peek_times": [],
        "recent_keys": [],
    }


def _load_coach_state() -> Tuple[Dict[str, Any], bool]:
    state = _default_coach_state()
    if not os.path.exists(COACH_STATE):
        return state, False
    try:
        with open(COACH_STATE, encoding="utf-8") as f:
            loaded = json.load(f)
        if isinstance(loaded, dict):
            state.update(loaded)
        return state, True
    except (OSError, json.JSONDecodeError):
        return state, False


def _save_coach_state(state: Dict[str, Any]) -> None:
    os.makedirs(os.path.dirname(COACH_STATE), exist_ok=True)
    fd, tmp_path = tempfile.mkstemp(prefix=".coach-", suffix=".json", dir=os.path.dirname(COACH_STATE))
    try:
        os.chmod(tmp_path, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(state, f, indent=2, sort_keys=True)
            f.write("\n")
        os.replace(tmp_path, COACH_STATE)
    except OSError:
        try:
            os.unlink(tmp_path)
        except OSError:
            pass


def _with_coach_lock(fn):
    os.makedirs(os.path.dirname(COACH_LOCK), exist_ok=True)
    with open(COACH_LOCK, "a+", encoding="utf-8") as lf:
        fcntl.flock(lf.fileno(), fcntl.LOCK_EX)
        try:
            return fn()
        finally:
            fcntl.flock(lf.fileno(), fcntl.LOCK_UN)


def send_coach_notification(title: str, body: str) -> bool:
    """Send a low-urgency, self-replacing desktop toast (or tmux status toast headless)."""
    if shutil.which("notify-send") and (
        os.environ.get("WAYLAND_DISPLAY")
        or os.environ.get("DISPLAY")
        or os.environ.get("DBUS_SESSION_BUS_ADDRESS")
    ):
        try:
            res = subprocess.run(
                [
                    "notify-send",
                    "-u", "low",
                    "-t", "5000",
                    "-a", "Shortcut Coach",
                    "-i", "input-keyboard",
                    "-h", "string:x-canonical-private-synchronous:key-coach",
                    title,
                    body,
                ],
                capture_output=True,
                timeout=3,
            )
            if res.returncode == 0:
                return True
        except (OSError, subprocess.TimeoutExpired):
            pass
    if shutil.which("tmux") and os.environ.get("TMUX"):
        try:
            res = subprocess.run(
                ["tmux", "display-message", "-d", "4000", f"⌨ {title}: {body}"],
                capture_output=True,
                timeout=2,
            )
            return res.returncode == 0
        except (OSError, subprocess.TimeoutExpired):
            pass
    return False


def _coach_eval_press(p: Press, state: Dict[str, Any]) -> Optional[Tuple[str, str, str]]:
    """Return (rule_id, title, body) if a single logged press had a faster H=0 path."""
    if p.ctx == "tmux":
        if p.key in ("prefix:Space", "prefix:C-Space"):
            state["cockpit_opened_ts"] = p.ts
            return None
        if p.key.startswith("root:MouseDown1Status") and p.state == "window":
            return (
                "mouse_tab",
                "Shortcut Coach · Window Tab",
                "Tab click → use Prefix + f (hints), Ctrl + ` or Ctrl + 1..9",
            )
        if p.key == "root:MouseDown1Pane" and p.state == "pane":
            return (
                "mouse_pane",
                "Shortcut Coach · Pane Focus",
                "Pane click → use Ctrl + h / j / k / l from Home Row",
            )
        if not MOUSE_RE.search(p.key) and p.key not in COACH_REPEAT_OK_KEYS:
            recent = [r for r in state.get("recent_keys", []) if p.ts - r[0] <= 3]
            recent.append([p.ts, p.key])
            state["recent_keys"] = recent[-6:]
            same = [r for r in recent if r[1] == p.key]
            if len(same) == 3:
                pretty = key_name(f"tmux:{p.key}")
                return (
                    "key_repeat",
                    "Shortcut Coach · Direct Jump",
                    f"{pretty} pressed 3× → jump straight with Prefix + f or Ctrl + 1..9",
                )
        return None

    if p.ctx.startswith("cockpit"):
        opened_ts = int(state.get("cockpit_opened_ts") or 0)
        state["cockpit_opened_ts"] = 0
        if p.key == "enter" and p.state in WAITING:
            return (
                "cockpit_waiting",
                "Shortcut Coach · Waiting Agent",
                "Cockpit → Enter on waiting agent → use Prefix + j (1 chord)",
            )
        if p.key in GIT_KEYS and p.target and p.target == p.origin:
            return (
                "cockpit_own_git",
                "Shortcut Coach · Git Review",
                "Cockpit → g on this window → press Ctrl + G directly",
            )
        if p.key in ("s", "ctrl-s"):
            return (
                "cockpit_session",
                "Shortcut Coach · Sessions",
                "Cockpit → s → press Prefix + s directly",
            )
        if p.key == "esc" and opened_ts and 0 <= p.ts - opened_ts <= 15:
            peeks = [t for t in state.get("peek_times", []) if p.ts - t <= PEEK_WINDOW_SECS]
            peeks.append(p.ts)
            state["peek_times"] = peeks[-5:]
            if len(peeks) >= 3:
                state["peek_times"] = []
                return (
                    "cockpit_peek",
                    "Shortcut Coach · Agent Status",
                    "3× Cockpit → Esc glances → check status bar pills or Prefix + j",
                )
    return None


def _coach_eval_shell(command: str) -> Optional[Tuple[str, str, str]]:
    cmd = re.sub(r"\s+", " ", command).strip()
    if not cmd:
        return None
    if cmd.startswith("cd "):
        arg = cmd[3:].strip()
        if arg not in ("", "-", "..", "~", "../..", "./"):
            return (
                "shell_cd",
                "Shortcut Coach · Navigation",
                "Typed cd <path> → use j <query> (frecency) or Tab on empty prompt",
            )
        return None
    for rule_id, rx, title, body in SHELL_COACH_RULES:
        if rx.match(cmd):
            return (rule_id, title, body)
    return None


def _coach_can_notify(rule_id: str, state: Dict[str, Any], now: int) -> bool:
    if os.environ.get("KEY_COACH") == "0":
        return False
    if not state.get("enabled", True):
        return False
    if now < int(state.get("snooze_until") or 0):
        return False
    cooldown = _coach_cooldown()
    min_gap = _coach_min_gap(cooldown)
    last_any = int(state.get("last_any") or 0)
    if min_gap > 0 and now - last_any < min_gap:
        return False
    last_rule = int(state.get("last_notified", {}).get(rule_id) or 0)
    if cooldown > 0 and now - last_rule < cooldown:
        return False
    return True


def _coach_emit(candidate: Tuple[str, str, str], state: Dict[str, Any], now: int) -> bool:
    rule_id, title, body = candidate
    if not _coach_can_notify(rule_id, state, now):
        return False
    if send_coach_notification(title, body):
        state.setdefault("last_notified", {})[rule_id] = now
        state["last_any"] = now
        return True
    return False


def coach_check() -> int:
    def _run() -> int:
        state, existed = _load_coach_state()
        if not os.path.exists(KEYS_TSV):
            if not existed:
                _save_coach_state(state)
            return 0
        st = os.stat(KEYS_TSV)
        if not existed:
            # First run: anchor at current EOF so historical events never trigger a flood.
            state["inode"] = st.st_ino
            state["offset"] = st.st_size
            _save_coach_state(state)
            return 0
        if st.st_ino != state.get("inode") or st.st_size < int(state.get("offset") or 0):
            state["inode"] = st.st_ino
            state["offset"] = 0
        if st.st_size == int(state.get("offset") or 0):
            return 0
        with open(KEYS_TSV, "rb") as f:
            f.seek(int(state["offset"]))
            chunk = f.read()
            new_offset = f.tell()
        state["offset"] = new_offset
        state["inode"] = st.st_ino

        now = int(time.time())
        last_candidate: Optional[Tuple[str, str, str]] = None
        for raw in chunk.decode("utf-8", errors="ignore").splitlines():
            p = raw.rstrip("\n").split("\t")
            if len(p) < 3 or not p[0].isdigit():
                continue
            p += [""] * (6 - len(p))
            press = Press(int(p[0]), p[1], p[2], p[3], p[4], p[5])
            cand = _coach_eval_press(press, state)
            if cand is not None:
                last_candidate = cand
        if last_candidate is not None:
            _coach_emit(last_candidate, state, now)
        _save_coach_state(state)
        return 0

    return _with_coach_lock(_run)


def coach_shell(command: str) -> int:
    cand = _coach_eval_shell(command)
    if cand is None:
        return 0

    def _run() -> int:
        state, existed = _load_coach_state()
        if not existed and os.path.exists(KEYS_TSV):
            st = os.stat(KEYS_TSV)
            state["inode"] = st.st_ino
            state["offset"] = st.st_size
        _coach_emit(cand, state, int(time.time()))
        _save_coach_state(state)
        return 0

    return _with_coach_lock(_run)


def coach_toggle(enabled: bool) -> int:
    def _run() -> int:
        state, existed = _load_coach_state()
        if not existed and os.path.exists(KEYS_TSV):
            st = os.stat(KEYS_TSV)
            state["inode"] = st.st_ino
            state["offset"] = st.st_size
        state["enabled"] = enabled
        if enabled:
            state["snooze_until"] = 0
        _save_coach_state(state)
        print(f"key-coach: {'enabled' if enabled else 'disabled'}")
        return 0

    return _with_coach_lock(_run)


def coach_snooze(minutes: int) -> int:
    def _run() -> int:
        state, existed = _load_coach_state()
        if not existed and os.path.exists(KEYS_TSV):
            st = os.stat(KEYS_TSV)
            state["inode"] = st.st_ino
            state["offset"] = st.st_size
        until = int(time.time()) + max(1, minutes) * 60
        state["snooze_until"] = until
        _save_coach_state(state)
        print(f"key-coach: snoozed for {max(1, minutes)}m (until {time.strftime('%H:%M', time.localtime(until))})")
        return 0

    return _with_coach_lock(_run)


def coach_status() -> int:
    state, existed = _load_coach_state()
    now = int(time.time())
    enabled = state.get("enabled", True) and os.environ.get("KEY_COACH") != "0"
    snooze_until = int(state.get("snooze_until") or 0)
    snoozed = snooze_until > now
    cooldown = _coach_cooldown()
    status = "snoozed" if snoozed else ("enabled" if enabled else "disabled")
    if snoozed:
        rem = (snooze_until - now + 59) // 60
        status += f" ({rem}m left)"
    print(f"key-coach: {status} · cooldown={cooldown}s · min_gap={_coach_min_gap(cooldown)}s")
    print(f"  state:   {COACH_STATE} ({'initialized' if existed else 'not yet initialized'})")
    print(f"  log:     {KEYS_TSV} (offset={state.get('offset', 0)})")
    if shutil.which("systemctl"):
        res = subprocess.run(
            ["systemctl", "--user", "is-active", "key-coach.path"],
            capture_output=True, text=True, timeout=3,
        )
        print(f"  watcher: key-coach.path ({res.stdout.strip() or 'inactive'})")
    last = state.get("last_notified") or {}
    if last:
        print("  recent nudges:")
        for rule, ts in sorted(last.items(), key=lambda kv: -kv[1])[:8]:
            age_m = max(0, (now - int(ts)) // 60)
            print(f"    - {rule:18s} {age_m}m ago")
    return 0


def coach_test() -> int:
    ok = send_coach_notification(
        "Shortcut Coach · Ready",
        "Tab click → Prefix + f or Ctrl + 1..9 │ Waiting agent → Prefix + j",
    )
    print("key-coach: test notification sent" if ok else "key-coach: no notification channel available")
    return 0 if ok else 1


def main(argv: Optional[List[str]] = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="cmd")
    sub.add_parser("install")
    rep = sub.add_parser("report")
    rep.add_argument("--days", type=int, default=14)
    coach_p = sub.add_parser("coach")
    coach_sub = coach_p.add_subparsers(dest="coach_cmd")
    coach_sub.add_parser("check")
    coach_sub.add_parser("status")
    coach_sub.add_parser("on")
    coach_sub.add_parser("off")
    coach_sub.add_parser("test")
    sn = coach_sub.add_parser("snooze")
    sn.add_argument("minutes", type=int, nargs="?", default=60)
    sh = coach_sub.add_parser("shell")
    sh.add_argument("command", nargs="+")

    args = parser.parse_args(argv)
    if args.cmd == "install":
        return install()
    if args.cmd == "coach":
        c = args.coach_cmd or "status"
        if c == "check":
            return coach_check()
        if c == "shell":
            return coach_shell(" ".join(args.command))
        if c == "on":
            return coach_toggle(True)
        if c == "off":
            return coach_toggle(False)
        if c == "snooze":
            return coach_snooze(args.minutes)
        if c == "test":
            return coach_test()
        return coach_status()
    return report(getattr(args, "days", 14))


if __name__ == "__main__":
    sys.exit(main())
