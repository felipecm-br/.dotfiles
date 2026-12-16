#!/usr/bin/env bash
# hypr-look.sh — Self-contained backend for the fecavmi.hypr-look Quickshell panel.
# Manages Hyprland active border gradients (style, speed, angle) and animation curves
# with instant live preview via `hyprctl eval`, zero-flash Esc undo, and symlink-safe
# persistence.
#
# Usage:
#   hypr-look.sh status
#   hypr-look.sh preview-border <tpl_path> <speed> <angle>
#   hypr-look.sh preview-anim   <anim_path> <speed>
#   hypr-look.sh toggle-anims   <true|false>
#   hypr-look.sh apply          <tpl_path|-> <anim_path|-> <speed> <angle> <enabled:true|false|keep>
#   hypr-look.sh restore
set -eo pipefail

BORDERS_DIR="$HOME/.config/hypr/borders"
ANIMS_DIR="$HOME/.config/hypr/animations"
TPL_DEST="$HOME/.config/omarchy/themed/hyprland.lua.tpl"
ANIM_DEST="$HOME/.config/hypr/animations.lua"
LIVE_THEME_LUA="$HOME/.local/state/omarchy/current/theme/hyprland.lua"
COLORS_FILE="$HOME/.local/state/omarchy/current/theme/colors.toml"

# Clamp speed to Hyprland 0.57 Lua's valid range (0 = static, 1..100 = tenths of a second per loop).
clamp_speed() {
  local s="${1:-100}"
  [[ "$s" =~ ^[0-9]+$ ]] || s=100
  (( s > 100 )) && s=100
  printf '%s' "$s"
}

clamp_angle() {
  local a="${1:-45}"
  [[ "$a" =~ ^[0-9]+$ ]] || a=45
  printf '%s' "$(( a % 360 ))"
}

# Execute a Lua file live in Hyprland via dofile() (avoiding CLI flag parsing on leading
# `--` comments and avoiding `hyprctl reload` which resets animations and fires Omarchy's
# config.reloaded hooks).
eval_lua_file() {
  local lua_file="$1"
  [[ -f "$lua_file" ]] || return 0
  hyprctl eval "dofile(\"$lua_file\")" >/dev/null 2>&1 || true
}

# Hyprland's CAnimatedDecorationGradient stops its borderangle loop when disabled and
# only restarts it on onWindowFocus() / onWindowMap(). Re-focusing the active window
# restarts m_angleProgress in place without changing workspaces or reloading config.
kick_borderangle_lua() {
  printf '\nlocal _w = hl.get_active_window(); if _w then hl.dispatch(hl.dsp.focus({ window = _w })) end\n'
}

borderangle_lua() {
  local speed="$1"
  if (( speed == 0 )); then
    printf '\nhl.animation({ leaf = "borderangle", enabled = false })\n'
  else
    printf '\nhl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })\n'
    printf 'hl.animation({ leaf = "borderangle", enabled = true, speed = %s, bezier = "linear", style = "loop" })\n' "$speed"
    kick_borderangle_lua
  fi
}

# Write content through symlinks without replacing the symlink itself (preserves Stow links).
write_preserving_link() {
  local dest="$1"
  local content_file="$2"
  mkdir -p "$(dirname "$dest")"
  local target="$dest"
  if [[ -L "$dest" ]]; then
    target="$(readlink -f "$dest")"
  fi
  cat "$content_file" > "$target"
}

render_border_lua() {
  local tpl_path="$1"
  local angle="$2"
  local out_file="$3"

  python3 - "$tpl_path" "$angle" "$COLORS_FILE" "$out_file" <<'PY'
import os, re, subprocess, sys

tpl_path, angle, colors_file, out_file = sys.argv[1:5]
colors = {}
if os.path.isfile(colors_file):
    try:
        out = subprocess.check_output(
            ["omarchy-theme-color", "--file", colors_file, "--all"],
            text=True,
        )
        for line in out.splitlines():
            if "\t" in line:
                k, v = line.split("\t", 1)
                colors[k.strip()] = v.strip()
    except Exception:
        with open(colors_file, encoding="utf-8") as f:
            for line in f:
                m = re.match(r'\s*([A-Za-z0-9_]+)\s*=\s*["\']([^"\']+)["\']', line)
                if m:
                    colors[m.group(1)] = m.group(2)

text = open(tpl_path, encoding="utf-8").read()
text = re.sub(r'angle\s*=\s*\d+', f'angle = {int(angle)}', text)

def repl(match):
    key = match.group(1).strip()
    if key.endswith("_strip"):
        base = key[:-6]
        val = colors.get(base, "")
        return val.lstrip("#") if val else match.group(0)
    return colors.get(key, match.group(0))

rendered = re.sub(r'\{\{\s*([A-Za-z0-9_]+)\s*\}\}', repl, text)
os.makedirs(os.path.dirname(out_file), exist_ok=True)
with open(out_file, "w", encoding="utf-8") as f:
    f.write(rendered)
PY
}

patch_anim_lua() {
  local src_file="$1"
  local speed="$2"
  local enabled="$3"
  local out_file="$4"

  python3 - "$src_file" "$speed" "$enabled" "$out_file" <<'PY'
import re, sys

src_file, speed_s, enabled_s, out_file = sys.argv[1:5]
speed = max(0, min(100, int(speed_s)))
text = open(src_file, encoding="utf-8").read()

if enabled_s in ("true", "false"):
    text = re.sub(
        r'animations\s*=\s*\{\s*enabled\s*=\s*(?:true|false)\s*\}',
        f'animations = {{ enabled = {enabled_s} }}',
        text,
    )

if speed == 0:
    ba_line = 'hl.animation({ leaf = "borderangle", enabled = false })'
else:
    ba_line = f'hl.animation({{ leaf = "borderangle", enabled = true, speed = {speed}, bezier = "linear", style = "loop" }})'

if speed > 0 and 'hl.curve("linear"' not in text:
    if re.search(r'hl\.animation\(', text):
        text = re.sub(
            r'(hl\.animation\()',
            'hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })\n\\1',
            text,
            count=1,
        )
    else:
        text = text.rstrip() + '\nhl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })\n'

if re.search(r'hl\.animation\(\{\s*leaf\s*=\s*"borderangle"[^)]*\)', text):
    text = re.sub(r'hl\.animation\(\{\s*leaf\s*=\s*"borderangle"[^)]*\)', ba_line, text)
else:
    text = text.rstrip() + f'\n{ba_line}\n'

def mirror_child_leaves(text):
    """Ensure child leaves overridden by Omarchy defaults (windowsIn, layersIn/Out,
    fadeIn/Out, fadeLayersIn/Out) follow the preset's parent windows/layers/fade rules
    unless the preset explicitly defines them."""
    existing = set(re.findall(r'leaf\s*=\s*"([^"]+)"', text))
    parent_lines = {}
    for m in re.finditer(r'hl\.animation\(\{\s*leaf\s*=\s*"([^"]+)"[^)]*\}\)', text):
        parent_lines[m.group(1)] = m.group(0)

    extra = []
    mirrors = [
        ("windows", ["windowsIn"]),
        ("layers", ["layersIn", "layersOut"]),
        ("fade", ["fadeIn", "fadeOut", "fadeLayersIn", "fadeLayersOut"]),
    ]
    for parent, children in mirrors:
        if parent not in parent_lines:
            continue
        base_line = parent_lines[parent]
        for child in children:
            if child not in existing:
                extra.append(re.sub(
                    r'(leaf\s*=\s*")' + re.escape(parent) + r'"',
                    rf'\1{child}"',
                    base_line,
                    count=1,
                ))
    if extra:
        text = text.rstrip() + "\n" + "\n".join(extra) + "\n"
    return text

text = mirror_child_leaves(text)

with open(out_file, "w", encoding="utf-8") as f:
    f.write(text)
PY
}

cmd_status() {
  python3 - "$BORDERS_DIR" "$ANIMS_DIR" "$TPL_DEST" "$ANIM_DEST" "$COLORS_FILE" <<'PY'
import glob, json, os, re, subprocess, sys

borders_dir, anims_dir, tpl_dest, anim_dest, colors_file = sys.argv[1:6]

# 1. Resolve active theme colors via omarchy-theme-color
colors = {}
if os.path.isfile(colors_file):
    try:
        out = subprocess.check_output(
            ["omarchy-theme-color", "--file", colors_file, "--all"],
            text=True,
        )
        for line in out.splitlines():
            if "\t" in line:
                k, v = line.split("\t", 1)
                colors[k.strip()] = v.strip()
    except Exception:
        pass

def first_comment(path):
    if not os.path.isfile(path):
        return ""
    with open(path, encoding="utf-8") as f:
        line = f.readline().strip()
    line = re.sub(r'^(--|#)\s*', '', line)
    return line

def split_title(raw):
    m = re.match(r'^(.+?)\s*\(([^)]+)\)\s*$', raw)
    if m:
        return m.group(1).strip(), m.group(2).strip()
    return raw.strip(), ""

def extract_colors(text):
    found = []
    for line in text.splitlines():
        if "active_border_color" in line and "=" in line:
            for tok in re.findall(r'\{\{\s*([A-Za-z0-9_]+)\s*\}\}', line):
                base = tok[:-6] if tok.endswith("_strip") else tok
                hexv = colors.get(base)
                if hexv and hexv.startswith("#"):
                    found.append(hexv)
            break
    if not found:
        acc = colors.get("accent", "#89b4fa")
        found = [acc]
    return found

# Detect active border title & angle
active_border_header = first_comment(tpl_dest)
angle = 45
if os.path.isfile(tpl_dest):
    tpl_txt = open(tpl_dest, encoding="utf-8").read()
    m = re.search(r'angle\s*=\s*(\d+)', tpl_txt)
    if m:
        angle = int(m.group(1)) % 360

# Detect active animation header, enabled flag, and borderangle speed
active_anim_header = first_comment(anim_dest)
speed = 100
anim_enabled = True
if os.path.isfile(anim_dest):
    anim_txt = open(anim_dest, encoding="utf-8").read()
    if re.search(r'leaf\s*=\s*"borderangle"[^)]*enabled\s*=\s*false', anim_txt):
        speed = 0
    else:
        m = re.search(r'leaf\s*=\s*"borderangle"[^)]*speed\s*=\s*(\d+)', anim_txt)
        if m:
            speed = min(100, int(m.group(1)))
    m_en = re.search(r'animations\s*=\s*\{\s*enabled\s*=\s*(true|false)', anim_txt)
    if m_en:
        anim_enabled = m_en.group(1) == "true"

# Live hyprctl override for animations:enabled if available
try:
    opt = json.loads(subprocess.check_output(["hyprctl", "getoption", "animations:enabled", "-j"], text=True))
    if "int" in opt:
        anim_enabled = bool(opt["int"])
except Exception:
    pass

# Build border presets
borders = []
for f in sorted(glob.glob(os.path.join(borders_dir, "*.lua.tpl"))):
    raw_title = first_comment(f) or os.path.basename(f)
    title, subtitle = split_title(raw_title)
    txt = open(f, encoding="utf-8").read()
    borders.append({
        "id": os.path.basename(f).replace(".lua.tpl", ""),
        "path": f,
        "title": title,
        "subtitle": subtitle,
        "colors": extract_colors(txt),
        "hasAngle": "angle =" in txt or "angle=" in txt,
        "isActive": raw_title == active_border_header,
    })

# Build animation presets
def anim_summary(txt):
    m_win = re.search(r'leaf\s*=\s*"windows"[^)]*speed\s*=\s*(\d+)[^)]*style\s*=\s*"([^"]+)"', txt)
    m_ws = re.search(r'leaf\s*=\s*"workspaces"[^)]*speed\s*=\s*(\d+)', txt)
    parts = []
    if m_win:
        parts.append(f"{m_win.group(2)} · speed {m_win.group(1)}")
    else:
        m_w2 = re.search(r'leaf\s*=\s*"windows"[^)]*speed\s*=\s*(\d+)', txt)
        if m_w2:
            parts.append(f"speed {m_w2.group(1)}")
    if m_ws:
        parts.append(f"workspaces {m_ws.group(1)}")
    return " · ".join(parts) if parts else "Custom curve"

def anim_preview(txt):
    curves = {
        "default": [0.0, 0.75, 0.15, 1.0],
        "linear": [0.0, 0.0, 1.0, 1.0],
        "easeOutQuint": [0.23, 1.0, 0.32, 1.0],
    }
    for m in re.finditer(
        r'hl\.curve\(\s*"([^"]+)"\s*,\s*\{[^}]*points\s*=\s*\{\s*\{\s*([-0-9.]+)\s*,\s*([-0-9.]+)\s*\}\s*,\s*\{\s*([-0-9.]+)\s*,\s*([-0-9.]+)\s*\}\s*\}',
        txt,
    ):
        curves[m.group(1)] = [float(m.group(i)) for i in range(2, 6)]

    # Prefer windowsIn if explicitly defined (e.g. 01-hyde), otherwise windows
    leaf_match = re.search(r'hl\.animation\(\{\s*leaf\s*=\s*"windowsIn"([^)]*)\}\)', txt)
    if not leaf_match:
        leaf_match = re.search(r'hl\.animation\(\{\s*leaf\s*=\s*"windows"([^)]*)\}\)', txt)
    body = leaf_match.group(1) if leaf_match else ""

    m_sp = re.search(r'speed\s*=\s*([0-9.]+)', body)
    m_bz = re.search(r'bezier\s*=\s*"([^"]+)"', body)
    m_st = re.search(r'style\s*=\s*"([^"]+)"', body)

    speed_val = float(m_sp.group(1)) if m_sp else 4.0
    bz_name = m_bz.group(1) if m_bz else "default"
    style_val = m_st.group(1) if m_st else "popin"
    pts = curves.get(bz_name, curves["default"])
    m_pct = re.search(r'popin\s+(\d+)%', style_val)
    popin_pct = int(m_pct.group(1)) if m_pct else 0

    return {
        "curveName": bz_name,
        "bezier": pts,
        "speed": speed_val,
        "style": style_val,
        "popinPercent": popin_pct,
    }

animations = []
for f in sorted(glob.glob(os.path.join(anims_dir, "*.lua"))):
    raw_title = first_comment(f) or os.path.basename(f)
    clean_title = re.sub(r'\s+Style$', '', raw_title)
    clean_title = re.sub(r'\s*\(Hyprland Desktop Environment\)', '', clean_title)
    txt = open(f, encoding="utf-8").read()
    animations.append({
        "id": os.path.basename(f).replace(".lua", ""),
        "path": f,
        "title": clean_title,
        "summary": anim_summary(txt),
        "preview": anim_preview(txt),
        "isActive": raw_title == active_anim_header,
    })

print(json.dumps({
    "speed": speed,
    "angle": angle,
    "animationsEnabled": anim_enabled,
    "borders": borders,
    "animations": animations,
}, ensure_ascii=False))
PY
}

cmd_preview_border() {
  local tpl_path="${1:-}"
  local speed
  local angle
  [[ -f "$tpl_path" ]] || { echo "Border template not found: $tpl_path" >&2; exit 1; }
  speed="$(clamp_speed "${2:-100}")"
  angle="$(clamp_angle "${3:-45}")"

  local tmp_lua
  tmp_lua=$(mktemp --suffix=.lua)
  trap 'rm -f "$tmp_lua"' RETURN
  render_border_lua "$tpl_path" "$angle" "$tmp_lua"
  borderangle_lua "$speed" >> "$tmp_lua"
  eval_lua_file "$tmp_lua"
}

cmd_apply_border() {
  local tpl_path="${1:-}"
  local speed="${2:-100}"
  local angle="${3:-45}"
  cmd_apply "$tpl_path" "-" "$speed" "$angle" "keep"
}

cmd_preview_anim() {
  local anim_path="${1:-}"
  local speed
  local enabled="${3:-true}"
  [[ -f "$anim_path" ]] || { echo "Animation preset not found: $anim_path" >&2; exit 1; }
  speed="$(clamp_speed "${2:-100}")"
  [[ "$enabled" == "true" || "$enabled" == "false" ]] || enabled="true"

  local tmp_lua
  tmp_lua=$(mktemp --suffix=.lua)
  trap 'rm -f "$tmp_lua"' RETURN
  patch_anim_lua "$anim_path" "$speed" "$enabled" "$tmp_lua"
  if [[ "$enabled" == "true" ]] && (( speed > 0 )); then
    kick_borderangle_lua >> "$tmp_lua"
  fi
  eval_lua_file "$tmp_lua"
}

cmd_apply_anim() {
  local anim_path="${1:-}"
  local speed="${2:-100}"
  local enabled="${3:-true}"
  cmd_apply "-" "$anim_path" "$speed" "45" "$enabled"
}

cmd_toggle_anims() {
  local enabled="${1:-true}"
  [[ "$enabled" == "true" || "$enabled" == "false" ]] || exit 1
  if [[ "$enabled" == "true" ]]; then
    hyprctl eval 'hl.config({ animations = { enabled = true } }); local _w = hl.get_active_window(); if _w then hl.dispatch(hl.dsp.focus({ window = _w })) end' >/dev/null 2>&1 || true
  else
    hyprctl eval 'hl.config({ animations = { enabled = false } })' >/dev/null 2>&1 || true
  fi
}

cmd_apply() {
  local tpl_path="${1:--}"
  local anim_path="${2:--}"
  local speed
  local angle
  local enabled="${5:-keep}"
  speed="$(clamp_speed "${3:-100}")"
  angle="$(clamp_angle "${4:-45}")"

  if [[ "$tpl_path" != "-" && -f "$tpl_path" ]]; then
    local tmp_tpl
    tmp_tpl=$(mktemp)
    sed -E "s/angle = [0-9]+/angle = $angle/g" "$tpl_path" > "$tmp_tpl"
    write_preserving_link "$TPL_DEST" "$tmp_tpl"
    rm -f "$tmp_tpl"
    render_border_lua "$tpl_path" "$angle" "$LIVE_THEME_LUA"
  fi

  local anim_src="$ANIM_DEST"
  if [[ "$anim_path" != "-" && -f "$anim_path" ]]; then
    anim_src="$anim_path"
  fi
  if [[ -f "$anim_src" ]]; then
    local tmp_anim
    tmp_anim=$(mktemp)
    patch_anim_lua "$anim_src" "$speed" "$enabled" "$tmp_anim"
    write_preserving_link "$ANIM_DEST" "$tmp_anim"
    rm -f "$tmp_anim"
  fi

  cmd_restore
}

cmd_restore() {
  local tmp_lua
  local tmp_anim
  tmp_lua=$(mktemp --suffix=.lua)
  tmp_anim=$(mktemp --suffix=.lua)
  trap 'rm -f "$tmp_lua" "$tmp_anim"' RETURN
  : > "$tmp_lua"
  [[ -f "$LIVE_THEME_LUA" ]] && { cat "$LIVE_THEME_LUA" >> "$tmp_lua"; printf '\n' >> "$tmp_lua"; }
  if [[ -f "$ANIM_DEST" ]]; then
    local saved_speed=100
    if grep -Eq 'leaf[[:space:]]*=[[:space:]]*"borderangle"[^)]*enabled[[:space:]]*=[[:space:]]*false' "$ANIM_DEST"; then
      saved_speed=0
    else
      local parsed
      parsed="$(sed -nE 's/.*leaf[[:space:]]*=[[:space:]]*"borderangle"[^)]*speed[[:space:]]*=[[:space:]]*([0-9]+).*/\1/p' "$ANIM_DEST" | head -n 1)"
      [[ -n "$parsed" ]] && saved_speed="$(clamp_speed "$parsed")"
    fi
    patch_anim_lua "$ANIM_DEST" "$saved_speed" "keep" "$tmp_anim"
    cat "$tmp_anim" >> "$tmp_lua"
    if (( saved_speed > 0 )); then
      kick_borderangle_lua >> "$tmp_lua"
    fi
  fi
  eval_lua_file "$tmp_lua"
}

case "${1:-status}" in
  status)         cmd_status ;;
  preview-border) shift; cmd_preview_border "$@" ;;
  apply-border)   shift; cmd_apply_border "$@" ;;
  preview-anim)   shift; cmd_preview_anim "$@" ;;
  apply-anim)     shift; cmd_apply_anim "$@" ;;
  toggle-anims)   shift; cmd_toggle_anims "$@" ;;
  apply)          shift; cmd_apply "$@" ;;
  restore)        cmd_restore ;;
  *)
    sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'
    exit 1
    ;;
esac
