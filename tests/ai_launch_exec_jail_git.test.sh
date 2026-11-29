#!/usr/bin/env bash
# tests/ai_launch_exec_jail_git.test.sh — ai-launch-exec pins .git (linked worktrees) and
# git config/hooks read-only inside ai-jail (P1b hardening).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
EXEC="$ROOT/utils/.local/bin/ai-launch-exec"
ok() { echo "ok: $*"; }
bad() { echo "FAIL: $*" >&2; exit 1; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

BIN="$TMP/bin"
mkdir -p "$BIN"
cat >"$BIN/ai-jail" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@"
EOF
chmod +x "$BIN/ai-jail"

# Use an isolated HOME with no .ai-jail inside the test dir and no waymux daemon noise.
FAKE_HOME="$TMP/home"
mkdir -p "$FAKE_HOME/.claude"

run_in() {
  local dir=$1
  (
    cd "$dir"
    env -u TMUX_PANE -u WAYMUX_HOOK_TOKEN -u AI_LAUNCH_CONTINUE \
      HOME="$FAKE_HOME" PATH="$BIN:/usr/bin:/bin" \
      "$EXEC" jail-claude-ask --model sonnet
  )
}

# 1. Normal repo: maps .git/config and .git/hooks read-only, no --worktree
repo="$TMP/repo"
git init -q "$repo"
git -C "$repo" config user.email "t@t"
git -C "$repo" config user.name "t"
echo hi >"$repo/a.txt"
git -C "$repo" add a.txt && git -C "$repo" commit -q -m init

out=$(run_in "$repo")
grep -qxF -- "$repo/.git/config" <<<"$out" || bad "normal repo missing .git/config map: $out"
grep -qxF -- "$repo/.git/hooks" <<<"$out" || bad "normal repo missing .git/hooks map: $out"
grep -qxF -- "--worktree" <<<"$out" && bad "normal repo should not pass --worktree: $out"
ok "normal repo maps .git/config and .git/hooks read-only"

# 2. Linked worktree (.bare layout like awt): passes --worktree, pins .git file, common config & hooks
bare="$TMP/bareproj/.bare"
wt="$TMP/bareproj/feat"
mkdir -p "$TMP/bareproj"
git init -q --bare "$bare"
echo "gitdir: ./.bare" >"$TMP/bareproj/.git"
git -C "$repo" push -q "$bare" HEAD:refs/heads/main
git --git-dir="$bare" symbolic-ref HEAD refs/heads/main
git --git-dir="$bare" worktree add -q -b feat "$wt" main

out=$(run_in "$wt")
grep -qxF -- "--worktree" <<<"$out" || bad "worktree missing --worktree: $out"
grep -qxF -- "$wt/.git" <<<"$out" || bad "worktree missing .git pin: $out"
grep -qxF -- "$bare/config" <<<"$out" || bad "worktree missing common config map: $out"
grep -qxF -- "$bare/hooks" <<<"$out" || bad "worktree missing common hooks map: $out"
ok "linked worktree passes --worktree and pins .git, common config, and hooks"

# 3. Non-git directory: no git maps added
nongit="$TMP/plain"
mkdir -p "$nongit"
out=$(run_in "$nongit")
grep -qE '(--worktree|/\.git)' <<<"$out" && bad "non-git dir should have no git maps: $out"
ok "non-git dir adds no git maps"

# 4. Jailed Antigravity (jail-agy-ask & jail-agy): pins git metadata, stow targets under ~/.gemini & ~/.agents/skills,
# enables --mise --agent-state, and runs ai-memory run [--yolo] agy
mkdir -p "$TMP/dot/antigravity/.gemini/antigravity-cli" \
         "$TMP/dot/antigravity/.gemini/hooks" \
         "$TMP/dot/antigravity/.gemini/config" \
         "$TMP/dot/agents-skills/.gemini/config" \
         "$TMP/dot/agents-skills/.agents/skills/waymux" \
         "$FAKE_HOME/.gemini/config" \
         "$FAKE_HOME/.agents/skills"
echo '{}' >"$TMP/dot/antigravity/.gemini/config/hooks.json"
echo '{}' >"$TMP/dot/agents-skills/.gemini/config/skills.json"
ln -s "$TMP/dot/antigravity/.gemini/antigravity-cli" "$FAKE_HOME/.gemini/antigravity-cli"
ln -s "$TMP/dot/antigravity/.gemini/hooks" "$FAKE_HOME/.gemini/hooks"
ln -s "$TMP/dot/antigravity/.gemini/config/hooks.json" "$FAKE_HOME/.gemini/config/hooks.json"
ln -s "$TMP/dot/agents-skills/.gemini/config/skills.json" "$FAKE_HOME/.gemini/config/skills.json"
ln -s "$TMP/dot/agents-skills/.agents/skills/waymux" "$FAKE_HOME/.agents/skills/waymux"

run_agy_in() {
  local dir=$1 agent=$2
  (
    cd "$dir"
    env -u TMUX_PANE -u WAYMUX_HOOK_TOKEN -u AI_LAUNCH_CONTINUE \
      HOME="$FAKE_HOME" PATH="$BIN:/usr/bin:/bin" \
      "$EXEC" "$agent" --model gemini-4-neon-high
  )
}

out=$(run_agy_in "$wt" jail-agy-ask)
grep -qxF -- "--mise" <<<"$out" || bad "jail-agy-ask missing --mise: $out"
grep -qxF -- "--agent-state" <<<"$out" || bad "jail-agy-ask missing --agent-state: $out"
grep -qxF -- "--worktree" <<<"$out" || bad "jail-agy-ask missing --worktree: $out"
grep -qxF -- "$wt/.git" <<<"$out" || bad "jail-agy-ask missing .git pin: $out"
grep -qxF -- "$TMP/dot/antigravity/.gemini/antigravity-cli" <<<"$out" || bad "jail-agy-ask missing antigravity-cli rw-map: $out"
grep -qxF -- "$TMP/dot/antigravity/.gemini/hooks" <<<"$out" || bad "jail-agy-ask missing hooks map: $out"
grep -qxF -- "$TMP/dot/antigravity/.gemini/config/hooks.json" <<<"$out" || bad "jail-agy-ask missing hooks.json map: $out"
grep -qxF -- "$TMP/dot/agents-skills/.gemini/config/skills.json" <<<"$out" || bad "jail-agy-ask missing skills.json map: $out"
grep -qxF -- "$FAKE_HOME/.agents/skills" <<<"$out" || bad "jail-agy-ask missing ~/.agents/skills map: $out"
grep -qxF -- "agy" <<<"$out" || bad "jail-agy-ask missing agy harness: $out"
grep -qxF -- "--yolo" <<<"$out" && bad "jail-agy-ask must not pass --yolo: $out"
ok "jail-agy-ask pins git + stow gemini/skills maps and launches ai-memory run agy"

out_yolo=$(run_agy_in "$repo" jail-agy)
grep -qxF -- "--yolo" <<<"$out_yolo" || bad "jail-agy missing --yolo: $out_yolo"
grep -qxF -- "agy" <<<"$out_yolo" || bad "jail-agy missing agy harness: $out_yolo"
grep -qxF -- "$repo/.git/config" <<<"$out_yolo" || bad "jail-agy missing .git/config map: $out_yolo"
ok "jail-agy passes --yolo and pins normal-repo git metadata"
