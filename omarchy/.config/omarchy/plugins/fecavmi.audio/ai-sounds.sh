#!/usr/bin/env bash
# ai-sounds.sh — Backend helper for the fecavmi.audio Omarchy bar panel.
# Manages per-event AI notification sounds (response, question, permission, error, triage).
#
# Usage:
#   ai-sounds.sh status [--json]              Active sound per event (+ catalog with --json)
#   ai-sounds.sh set <event> <path|none> [--quiet]
#                                             Persist sound for an event and preview it
#   ai-sounds.sh preview <path|none>          Non-overlapping audio preview at scheduled volume
#   ai-sounds.sh reset [event|all]            Clear runtime override(s) back to defaults/config.toml
set -eo pipefail

VALID_EVENTS="response question permission error triage"
PID_FILE="/tmp/ai-sound-preview-$USER.pid"

is_valid_event() {
  case "${1:-}" in
    response|question|permission|error|triage) return 0 ;;
    *) return 1 ;;
  esac
}

stop_preview() {
  if [[ -f "$PID_FILE" ]]; then
    local old_pid
    old_pid=$(< "$PID_FILE" 2>/dev/null || true)
    if [[ -n "$old_pid" ]] && kill -0 "$old_pid" 2>/dev/null; then
      kill -9 "$old_pid" 2>/dev/null || true
    fi
    rm -f "$PID_FILE"
  fi
}

cmd_preview() {
  local sound_path="${1:-}"
  stop_preview

  if [[ -z "$sound_path" || "$sound_path" == "none" || "$sound_path" == "off" || "$sound_path" == "disabled" || "$sound_path" == "muted" ]]; then
    return 0
  fi

  sound_path="${sound_path/#\~/$HOME}"
  [[ -f "$sound_path" ]] || return 0

  local play_bin="pw-play"
  if ! command -v pw-play >/dev/null 2>&1; then
    if command -v paplay >/dev/null 2>&1; then
      play_bin="paplay"
    elif command -v canberra-gtk-play >/dev/null 2>&1; then
      play_bin="canberra-gtk-play -f"
    else
      play_bin="mpv --no-video --volume=85"
    fi
  fi

  # Previews follow the scheduled chime volume, with an audible floor during muted slots.
  local vol
  vol="$(ai-sound-volume get 2>/dev/null || echo 100)"
  [[ "$vol" =~ ^[0-9]+$ ]] || vol=100
  (( vol == 0 )) && vol=50

  local vol_args=()
  case "$play_bin" in
    pw-play) vol_args=(--volume "$(awk -v v="$vol" 'BEGIN { printf "%.2f", v / 100 }')") ;;
    paplay)  vol_args=(--volume "$((vol * 65536 / 100))") ;;
    mpv*)    play_bin="mpv --no-video --volume=$vol" ;;
  esac

  setsid $play_bin "${vol_args[@]}" "$sound_path" </dev/null >/dev/null 2>&1 &
  echo "$!" > "$PID_FILE"
}

cmd_status() {
  local as_json=0
  [[ "${1:-}" == "--json" ]] && as_json=1

  python3 - "$as_json" <<'PY'
import glob, json, os, re, sys, tomllib

as_json = sys.argv[1] == "1"
home = os.path.expanduser("~")

EVENTS = [
    ("response",   "Response",          "󰗡", f"{home}/.local/share/sounds/ai/01-crystal-chime.wav"),
    ("question",   "Question",          "󱜻", f"{home}/.local/share/sounds/ai/02-gentle-ping.wav"),
    ("permission", "Permission",        "󰳌", f"{home}/.local/share/sounds/ai/06-cyber-pulse.wav"),
    ("error",      "Error / Stalled",   "", f"{home}/.local/share/sounds/ai/10-arcade-blip.wav"),
    ("triage",     "Triage (Prefix+j)", "󰮯", f"{home}/.local/share/sounds/ai/04-subtle-bell.wav"),
]

def format_name(path: str) -> str:
    if not path or path in ("none", "off", "disabled", "muted"):
        return "Muted"
    stem = os.path.splitext(os.path.basename(path))[0]
    stem = re.sub(r"^\d+-", "", stem)
    stem = stem.replace("-", " ").replace("_", " ")
    return " ".join(w[:1].upper() + w[1:] for w in stem.split())

def expand_home(p: str) -> str:
    if p == "~":
        return home
    if p.startswith("~/"):
        return os.path.join(home, p[2:])
    return p

waymux_sound = {}
waymux_cfg = f"{home}/.config/waymux/config.toml"
if os.path.isfile(waymux_cfg):
    try:
        with open(waymux_cfg, "rb") as f:
            waymux_sound = tomllib.load(f).get("sound") or {}
    except Exception:
        waymux_sound = {}

global_muted = any(
    os.path.exists(p)
    for p in (
        f"{home}/.config/omarchy/sounds/muted",
        f"{home}/.config/waymux/sounds/muted",
        f"{home}/.config/acpd/sounds/muted",
    )
)

def resolve_event(evt: str, default_path: str) -> tuple[str, bool]:
    if global_muted:
        return ("none", True)

    pointers = [
        f"{home}/.config/omarchy/sounds/ai-{evt}.sound",
        f"{home}/.config/waymux/sounds/{evt}.sound",
        f"{home}/.config/acpd/sounds/{evt}.sound",
    ]
    for ptr in pointers:
        if os.path.isfile(ptr):
            try:
                val = open(ptr, encoding="utf-8").read().strip()
            except OSError:
                continue
            if val.lower() in ("none", "off", "disabled", "muted"):
                return ("none", True)
            if val:
                exp = expand_home(val)
                if os.path.isfile(exp):
                    return (exp, False)

    direct = [
        f"{home}/.config/omarchy/sounds/ai-{evt}.wav",
        f"{home}/.config/omarchy/sounds/ai-{evt}.oga",
        f"{home}/.config/waymux/sounds/{evt}.wav",
        f"{home}/.config/acpd/sounds/{evt}.wav",
    ]
    for path in direct:
        if os.path.isfile(path):
            return (os.path.realpath(path), False)

    cfg_path = waymux_sound.get(evt)
    if not cfg_path and evt in ("question", "permission"):
        cfg_path = waymux_sound.get("response")
    if isinstance(cfg_path, str) and cfg_path.strip():
        exp = expand_home(cfg_path.strip())
        if os.path.isfile(exp):
            return (exp, False)

    if os.path.isfile(default_path):
        return (default_path, False)
    return ("none", True)

events_out = []
active_paths = set()
for evt_id, label, icon, default_path in EVENTS:
    path, muted = resolve_event(evt_id, default_path)
    if not muted:
        active_paths.add(path)
    events_out.append({
        "id": evt_id,
        "label": label,
        "icon": icon,
        "path": path,
        "name": format_name(path),
        "muted": muted,
    })

sounds_out = [{"path": "none", "name": "Muted", "group": "none"}]
seen = {"none"}

def add_sound(path: str, group: str):
    if path in seen or not os.path.isfile(path):
        return
    seen.add(path)
    sounds_out.append({"path": path, "name": format_name(path), "group": group})

for f in sorted(glob.glob(f"{home}/.local/share/sounds/ai/*.wav")):
    add_sound(f, "ai")

custom_files = []
for ext in ("wav", "ogg", "oga", "mp3", "flac", "opus"):
    custom_files.extend(glob.glob(f"{home}/.local/share/sounds/*.{ext}"))
for f in sorted(custom_files):
    add_sound(f, "custom")

for f in sorted(glob.glob("/usr/share/sounds/freedesktop/stereo/*.oga")):
    base = os.path.basename(f)
    if (base.startswith("audio-channel-") or base == "audio-test-signal.oga") and f not in active_paths:
        continue
    add_sound(f, "system")

for p in sorted(active_paths):
    add_sound(p, "custom")

if as_json:
    print(json.dumps({"events": events_out, "sounds": sounds_out}, ensure_ascii=False))
else:
    for e in events_out:
        print(f"{e['icon']}  {e['label']:<18}  {e['name']:<22}  {e['path']}")
PY
}

cmd_set() {
  local event="${1:-}"
  local sound_path="${2:-}"
  local quiet=0
  [[ "${3:-}" == "--quiet" ]] && quiet=1

  if ! is_valid_event "$event"; then
    echo "Error: invalid event '$event' (expected one of: $VALID_EVENTS)" >&2
    exit 1
  fi
  if [[ -z "$sound_path" ]]; then
    echo "Usage: ai-sounds.sh set <event> <path|none> [--quiet]" >&2
    exit 1
  fi

  mkdir -p "$HOME/.config/omarchy/sounds" "$HOME/.config/waymux/sounds"

  if [[ "$sound_path" != "none" && "$sound_path" != "off" && "$sound_path" != "disabled" && "$sound_path" != "muted" ]]; then
    rm -f "$HOME/.config/omarchy/sounds/muted" "$HOME/.config/waymux/sounds/muted"
  fi

  if [[ "$sound_path" == "none" || "$sound_path" == "off" || "$sound_path" == "disabled" || "$sound_path" == "muted" ]]; then
    echo "none" > "$HOME/.config/omarchy/sounds/ai-${event}.sound"
    echo "none" > "$HOME/.config/waymux/sounds/${event}.sound"
    rm -f "$HOME/.config/omarchy/sounds/ai-${event}.wav" "$HOME/.config/waymux/sounds/${event}.wav"
    if [[ "$event" == "response" ]]; then
      rm -f "$HOME/.config/waymux/sounds/ai-response.wav"
    fi
    (( quiet )) || cmd_preview "none"
    return 0
  fi

  sound_path="${sound_path/#\~/$HOME}"
  if [[ ! -f "$sound_path" ]]; then
    echo "Error: Sound file not found: $sound_path" >&2
    exit 1
  fi

  echo "$sound_path" > "$HOME/.config/omarchy/sounds/ai-${event}.sound"
  echo "$sound_path" > "$HOME/.config/waymux/sounds/${event}.sound"

  if [[ "$event" == "response" ]]; then
    ln -sf "$sound_path" "$HOME/.config/omarchy/sounds/ai-response.wav"
    ln -sf "$sound_path" "$HOME/.config/waymux/sounds/ai-response.wav"
  fi

  (( quiet )) || cmd_preview "$sound_path"
}

cmd_reset() {
  local target="${1:-all}"
  local evts
  if [[ "$target" == "all" ]]; then
    evts="$VALID_EVENTS"
  elif is_valid_event "$target"; then
    evts="$target"
  else
    echo "Error: invalid event '$target' (expected all or one of: $VALID_EVENTS)" >&2
    exit 1
  fi

  for e in $evts; do
    rm -f \
      "$HOME/.config/omarchy/sounds/ai-${e}.sound" \
      "$HOME/.config/omarchy/sounds/ai-${e}.wav" \
      "$HOME/.config/waymux/sounds/${e}.sound" \
      "$HOME/.config/waymux/sounds/${e}.wav"
    if [[ "$e" == "response" ]]; then
      rm -f "$HOME/.config/waymux/sounds/ai-response.wav"
    fi
  done
}

case "${1:-status}" in
  status)  shift || true; cmd_status "$@" ;;
  --json)  cmd_status --json ;;
  set)     shift; cmd_set "$@" ;;
  preview) shift; cmd_preview "$@" ;;
  reset)   shift; cmd_reset "$@" ;;
  *)
    sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'
    exit 1
    ;;
esac
