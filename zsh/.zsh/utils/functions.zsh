# ─────────────────────────────────────────────────────────────────────────────
# Dotfiles Helper Functions
# ─────────────────────────────────────────────────────────────────────────────

# lazygitrs - Run lazygitrs following the `border-gradient` toggle
# Exports the active palette (empty when off, which also overrides
# gui.borderGradient in ~/.config/lazygitrs/config.yml). A value already in the
# environment wins, so lazygitrs-popup.sh keeps passing its own.
#
lazygitrs() {
    local state palette
    local state_file="${XDG_STATE_HOME:-$HOME/.local/state}/border-gradient/state"
    [[ -r "$state_file" ]] && read -r state palette < "$state_file"
    [[ "$state" == on ]] || palette=""
    LAZYGITRS_BORDER_GRADIENT="${LAZYGITRS_BORDER_GRADIENT-$palette}" command lazygitrs "$@"
}

# killport - Kill whatever process (or Docker container) is listening on a port
# Usage: killport <port>
# Examples:
#   killport 1313   # kill the hugo dev server
#   killport 3000   # kill a node server
#   killport 5432   # free up postgres
#
killport() {
    local port="$1"
    if [[ -z "$port" ]]; then
        echo "Usage: killport <port>"
        return 1
    fi

    # ── Docker containers exposing the port ──────────────────────────────────
    local containers
    containers=$(docker ps --format '{{.ID}} {{.Names}} {{.Ports}}' 2>/dev/null \
        | grep -E "0\.0\.0\.0:${port}->|:::${port}->" \
        | awk '{print $1}')
    if [[ -n "$containers" ]]; then
        echo "$containers" | while read -r cid; do
            local name
            name=$(docker inspect --format '{{.Name}}' "$cid" 2>/dev/null | sed 's|^/||')
            echo "  Stopping Docker container: $name ($cid)"
            docker stop "$cid"
        done
        return 0
    fi

    # ── Regular OS process ───────────────────────────────────────────────────
    local pids
    pids=$(lsof -ti tcp:"$port" 2>/dev/null)
    if [[ -z "$pids" ]]; then
        echo "  Nothing is listening on port $port"
        return 0
    fi

    echo "$pids" | while read -r pid; do
        local cmd
        cmd=$(ps -p "$pid" -o comm= 2>/dev/null)
        echo "  Killing PID $pid ($cmd) on port $port"
        kill -9 "$pid"
    done
}

# dotadd - Copy current directory contents to dotfiles with proper stow structure
# Usage: dotadd <package-name> [files...]
#   If no files specified, copies all files in current directory
#
# Examples:
#   cd ~/.config/nvim && dotadd nvim          # Copy all nvim config
#   cd ~/.config/ghostty && dotadd ghostty config  # Copy specific file
#   dotadd zsh ~/.zshrc                       # Copy specific file from anywhere
#
dotadd() {
    local dotfiles_dir="${DOTFILES_DIR:-$HOME/.dotfiles/main}"
    local package="$1"
    shift

    if [[ -z "$package" ]]; then
        echo "Usage: dotadd <package-name> [files...]"
        echo "  Copies files to $dotfiles_dir/<package>/ with proper stow structure"
        return 1
    fi

    local files=("$@")
    local cwd="$PWD"

    # If no files specified, use all files in current directory
    if [[ ${#files[@]} -eq 0 ]]; then
        files=(*(N))  # (N) = nullglob, don't error if empty
        if [[ ${#files[@]} -eq 0 ]]; then
            echo "Error: No files found in current directory"
            return 1
        fi
    fi

    # Determine the relative path from $HOME
    local rel_path
    if [[ "$cwd" == "$HOME"* ]]; then
        rel_path="${cwd#$HOME/}"
    else
        echo "Error: Current directory must be under \$HOME"
        return 1
    fi

    # Target directory in dotfiles
    local target_dir="$dotfiles_dir/$package/$rel_path"

    echo "Package: $package"
    echo "Source:  $cwd"
    echo "Target:  $target_dir"
    echo "Files:   ${files[*]}"
    echo

    # Create target directory
    mkdir -p "$target_dir"

    # Copy files
    local copied=0
    local failed=0
    for file in "${files[@]}"; do
        if [[ -e "$file" ]]; then
            if cp -r "$file" "$target_dir/"; then
                echo "  ✓ $file"
                ((copied++))
            else
                echo "  ✗ $file (copy failed)"
                ((failed++))
            fi
        else
            echo "  ✗ $file (not found)"
            ((failed++))
        fi
    done

    echo
    echo "Copied $copied file(s), $failed failed"

    if [[ $copied -gt 0 ]]; then
        echo
        echo "Running stow to create symlinks..."
        (cd "$dotfiles_dir" && ./stow.sh -a "$package")
    fi
}


# wtr - Rename a worktrunk branch and its directory
# Usage: wtr [old-name] <new-name>
#   If old-name is omitted, it defaults to the branch of the current worktree.
#
# Examples:
#   wtr feature-auth login-redesign
#   wtr login-redesign (renames current worktree)
#
wtr() {
    local old_name
    local new_name

    if [[ "$#" -eq 1 ]]; then
        # Try to get the branch name from the current worktree
        old_name=$(git branch --show-current 2>/dev/null)
        if [[ -z "$old_name" ]]; then
            echo "Error: Not in a git repository or no branch found."
            return 1
        fi
        new_name="$1"
    elif [[ "$#" -eq 2 ]]; then
        old_name="$1"
        new_name="$2"
    else
        echo "Usage: wtr [old-name] <new-name>"
        return 1
    fi

    # 1. Remove the current worktree while keeping the branch (--no-delete-branch)
    #    Run in foreground (--foreground) to ensure it's gone before renaming.
    # 2. Rename the branch in git
    # 3. Create the new worktree with the updated name
    wt remove --no-delete-branch --foreground "$old_name" && \
    git branch -m "$old_name" "$new_name" && \
    wt switch "$new_name"
}

# OSC 7 Working Directory Notification for GPU Terminals (Ghostty / Kitty)
# Emits OSC 7 escape sequence on every directory change so Ghostty & Tmux sync working directory
chpwd() {
    printf "\033]7;file://%s%s\033\\" "${HOST:-$HOSTNAME}" "${PWD}"
}

# ─────────────────────────────────────────────────────────────────────────────
# Waymaker Smart Frecency Tracking & Jump (Zero-Friction 2.0)
# ─────────────────────────────────────────────────────────────────────────────

# Smart Sanitized chpwd hook: records directory visits in Waymaker frecency.
# Ephemeral, system, build, and noise directories are ignored to prevent database pollution.
wm_smart_chpwd() {
    (( $+commands[wm] )) || return 0

    case "$PWD" in
        /tmp*|/proc*|/sys*|*/.git*|*/node_modules*|*/target/debug*|*/target/release*|*/.direnv*)
            return 0
            ;;
        *)
            wm add "$PWD" >/dev/null 2>&1 &!
            ;;
    esac
}

autoload -Uz add-zsh-hook
add-zsh-hook -d chpwd wm_chpwd 2>/dev/null
add-zsh-hook chpwd wm_smart_chpwd

# Zero-fork preexec shortcut coach: only forks a background nudge when an exact
# slower CLI command is typed instead of its H=0 tmux/shell shortcut.
_key_coach_preexec() {
    [[ "${KEY_COACH:-1}" == "0" ]] && return 0
    (( $+commands[key-coach] )) || return 0
    local cmd="${1#"${1%%[![:space:]]*}"}"
    case "$cmd" in
        "cd -"|"cd .."|"cd ~"|"cd ../.."|"cd ./")
            return 0
            ;;
        "cd "*|"ai-quota"|"ai-quota "*|"ai-launch"|"ai-launch "*|"lazygitrs"|"lazygitrs "*|"lg"|"lg "*|"waymux checkpoint"*|"ai-failover"|"ai-prompt "*)
            key-coach shell -- "$cmd" >/dev/null 2>&1 &!
            ;;
    esac
}
add-zsh-hook preexec _key_coach_preexec

# Register a freshly cloned repository in Waymaker frecency so it is immediately
# discoverable as a session in the AI workflow picker (skipping /tmp scratch clones).
_wm_register_cloned_repo() {
    local dir="$1"
    (( $+commands[wm] )) || return 0
    [[ -n "$dir" && -d "$dir" ]] || return 0
    local abs="${dir:A}"
    case "$abs" in
        /tmp*|/proc*|/sys*) return 0 ;;
    esac
    wm add "$abs" >/dev/null 2>&1 &!
}

_wm_clone_target_dir() {
    local repo="$1" dest="$2"
    if [[ -n "$dest" ]]; then
        print -r -- "$dest"
        return 0
    fi
    [[ -n "$repo" ]] || return 1
    local name="${repo%/}"
    name="${name##*/}"
    name="${name##*:}"
    name="${name%.git}"
    [[ -n "$name" ]] && print -r -- "$name"
}

git() {
    command git "$@"
    local rc=$?
    if (( rc == 0 )) && [[ "$1" == "clone" ]]; then
        local -a pos=()
        local arg end_opts=0 skip_next=0 is_bare=0
        for arg in "${@:2}"; do
            if (( skip_next )); then
                skip_next=0
                continue
            fi
            if (( ! end_opts )); then
                case "$arg" in
                    --) end_opts=1; continue ;;
                    --bare|--mirror) is_bare=1; continue ;;
                    -b|--branch|-o|--origin|-u|--upload-pack|-c|--config|--depth|--shallow-since|--shallow-exclude|--reference|--reference-if-able|--separate-git-dir|--template|--filter|--jobs|-j|--server-option|--bundle-uri)
                        skip_next=1; continue ;;
                    -*) continue ;;
                esac
            fi
            pos+=("$arg")
        done
        if (( ! is_bare )); then
            local target
            target=$(_wm_clone_target_dir "${pos[1]:-}" "${pos[2]:-}")
            _wm_register_cloned_repo "$target"
        fi
    fi
    return $rc
}

gh() {
    command gh "$@"
    local rc=$?
    if (( rc == 0 )) && [[ "$1" == "repo" && "$2" == "clone" ]]; then
        local -a pos=()
        local arg skip_next=0
        for arg in "${@:3}"; do
            if (( skip_next )); then
                skip_next=0
                continue
            fi
            case "$arg" in
                --) break ;;
                -u|--upstream-remote-name) skip_next=1; continue ;;
                -*) continue ;;
            esac
            pos+=("$arg")
        done
        local target
        target=$(_wm_clone_target_dir "${pos[1]:-}" "${pos[2]:-}")
        _wm_register_cloned_repo "$target"
    fi
    return $rc
}

# j - Rapid directory jump with Zero-Friction Frecency 2.0
# Usage:
#   j           -> Jump to $HOME (rapid muscle memory)
#   j <dir>     -> Jump to literal directory if exists (or '-' for previous dir)
#   j <query>   -> Jump to highest-ranked frecency directory matching query
#   Fallback    -> Launch Waymaker interactive Jump Mode with query
j() {
    if (( $# == 0 )); then
        cd ~ || return 1
        return 0
    elif (( $# == 1 )); then
        local direct="${1/#\~/$HOME}"
        if [[ -d "$direct" || "$1" == "-" ]]; then
            cd "$direct" || return 1
            return 0
        fi
    fi

    (( $+commands[wm] )) || {
        echo "j: 'wm' (Waymaker) not found in PATH."
        return 1
    }

    local target
    target="$(wm list --dirs "$@" 2>/dev/null | head -n 1)"
    if [[ -n "$target" ]]; then
        target="${target%%$'\n'*}"
        target="${target/#\~/$HOME}"
        target="$(realpath "$target" 2>/dev/null || echo "$target")"
        if [[ -f "$target" ]]; then
            target="${target:h}"
        fi
        if [[ -d "$target" ]]; then
            cd "$target" || return 1
            return 0
        fi
    fi

    # Fast-path: headless resolution in current directory tree via wm -f (<10ms)
    local match
    match="$(wm -f "$*" 2>/dev/null | head -n 1)"
    if [[ -n "$match" ]]; then
        match="${match%%$'\n'*}"
        match="${match/#\~/$HOME}"
        match="$(realpath "$match" 2>/dev/null || echo "$match")"
        if [[ -f "$match" ]]; then
            match="${match:h}"
        fi
        if [[ -d "$match" ]]; then
            cd "$match" || return 1
            return 0
        fi
    fi

    # Fallback: interactive jump with initial query
    target="$(wm -o jump query.initial="$*" 2>/dev/null)"
    if [[ -n "$target" ]]; then
        target="${target%%$'\n'*}"
        target="${target/#\~/$HOME}"
        target="$(realpath "$target" 2>/dev/null || echo "$target")"
        if [[ -f "$target" ]]; then
            target="${target:h}"
        fi
        if [[ -d "$target" ]]; then
            cd "$target" || return 1
            return 0
        fi
    fi

    return 1
}

# ji - Interactive directory jump using Waymaker Jump Mode
# Usage: ji [query]
ji() {
    (( $+commands[wm] )) || {
        echo "ji: 'wm' (Waymaker) not found in PATH."
        return 1
    }

    local -a wm_args=(-o jump)
    if (( $# > 0 )); then
        wm_args+=(query.initial="$*")
    fi
    local target
    target="$(wm "${wm_args[@]}" 2>/dev/null)"
    if [[ -n "$target" ]]; then
        target="${target%%$'\n'*}"
        target="${target/#\~/$HOME}"
        target="$(realpath "$target" 2>/dev/null || echo "$target")"
        if [[ -f "$target" ]]; then
            target="${target:h}"
        fi
        if [[ -d "$target" ]]; then
            cd "$target" || return 1
            return 0
        fi
    fi

    return 1
}

alias z='j' 2>/dev/null
alias zi='ji' 2>/dev/null


# ai-fix - Capture last command, terminal error output, git status/diff, and dispatch to AI agent
# Usage: ai-fix [optional note]
ai-fix() {
    local last_status=$?
    local last_cmd
    last_cmd=$(fc -ln -1 2>/dev/null | sed 's/^[[:space:]]*//')
    if [[ -z "$last_cmd" ]]; then
        echo "ai-fix: No previous command found in history."
        return 1
    fi

    local user_note="$*"
    local last_output=""
    local git_context=""
    local repo_info=""

    # 1. Capture terminal scrollback from tmux (up to 45 lines)
    if [[ -n "$TMUX" ]]; then
        last_output=$(tmux capture-pane -p -S -80 2>/dev/null | sed '/^[[:space:]]*$/d' | tail -n 45)
    fi

    # 2. Capture Git & Worktree context (branch, status, recent diff)
    if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        local branch
        branch=$(git branch --show-current 2>/dev/null || git rev-parse --short HEAD 2>/dev/null)
        local root
        root=$(git rev-parse --show-toplevel 2>/dev/null)
        local git_st
        git_st=$(git status --short 2>/dev/null | head -n 15)
        local git_diff
        git_diff=$(git diff -U2 HEAD 2>/dev/null | head -n 60)
        [[ -z "$git_diff" ]] && git_diff=$(git diff -U2 2>/dev/null | head -n 60)

        repo_info="**Working Directory:** \`$PWD\` (Repo: \`${root##*/}\` on branch \`$branch\`)\n"

        if [[ -n "$git_st" ]]; then
            git_context+="**Git Status (Modified/Untracked):**\n\`\`\`text\n$git_st\n\`\`\`\n\n"
        fi
        if [[ -n "$git_diff" ]]; then
            git_context+="**Recent Git Diff (Working Tree vs HEAD):**\n\`\`\`diff\n$git_diff\n\`\`\`\n\n"
        fi
    else
        repo_info="**Working Directory:** \`$PWD\`\n"
    fi

    # 3. Build structured 360° prompt
    local prompt="The following command failed or produced an error in the terminal:\n\n"
    prompt+="$repo_info\n"
    prompt+="**Executed command:** \`$last_cmd\`"
    (( last_status != 0 )) && prompt+=" (Exit code: $last_status)"
    prompt+="\n\n"

    if [[ -n "$last_output" ]]; then
        prompt+="**Recent terminal output / traceback:**\n\`\`\`text\n$last_output\n\`\`\`\n\n"
    fi

    if [[ -n "$git_context" ]]; then
        prompt+="$git_context"
    fi

    if [[ -n "$user_note" ]]; then
        prompt+="**Developer note:** $user_note\n\n"
    fi

    prompt+="Please analyze the error concisely, identify the root cause in the context of the recent code changes, and provide the exact fix or shell command."

    echo "$(waymux icon agent) Enviando contexto 360° de '$last_cmd' ao agente..."

    if command -v opencode >/dev/null 2>&1; then
        opencode "$prompt"
    elif command -v agy >/dev/null 2>&1; then
        agy "$prompt"
    elif command -v claude >/dev/null 2>&1; then
        claude "$prompt"
    else
        echo "ai-fix: No agent ('opencode', 'agy' or 'claude') found in PATH."
        return 1
    fi
}

# wtj - Interactively select and jump (cd) into a Git Worktree via Waymaker
# Usage: wtj
wtj() {
    local target
    target=$(wm -o wt)
    if [[ -n "$target" && -d "$target" ]]; then
        cd "$target"
    fi
}

# bd - Jump directly back to an ancestor directory by name
# Usage: bd <parent-dir-name>
# Example: in /a/b/waymaker/src/foo, run 'bd waymaker' -> jumps directly to /a/b/waymaker
bd() {
    local target="$1"
    if [[ -z "$target" ]]; then
        cd ..
        return
    fi
    local curr="$PWD"
    while [[ "$curr" != "/" && "$curr" != "" ]]; do
        if [[ "$(basename "$curr")" == "$target" ]]; then
            cd "$curr"
            return 0
        fi
        curr="$(dirname "$curr")"
    done
    echo "bd: Ancestor directory '$target' not found."
    return 1
}

# waymux - Manage the Waymux daemon service
# Usage: waymux [status|start|stop|restart|logs|kill|<binary subcommand>...]
waymux() {
    local action="${1:-status}"
    case "$action" in
        start)
            systemctl --user start waymux.service && echo "waymux started"
            ;;
        stop)
            systemctl --user stop waymux.service && echo "waymux stopped"
            ;;
        restart)
            systemctl --user restart waymux.service && echo "waymux restarted"
            ;;
        status)
            systemctl --user status waymux.service
            ;;
        logs|log)
            journalctl --user -u waymux.service -f
            ;;
        kill)
            pkill -9 -x waymux 2>/dev/null && echo "waymux killed" || systemctl --user stop waymux.service
            ;;
        *)
            # Everything else (icon, icons, doctor, wt, cockpit, ...) is the binary's
            command waymux "$@"
            ;;
    esac
}
# ─────────────────────────────────────────────────────────────────────────────
# Zero-Friction File Transfer (PasteTo & MoveTo 2.0)
# ─────────────────────────────────────────────────────────────────────────────

typeset -g _WM_LAST_TARGET=""
typeset -g _MM_LAST_TARGET=""

# pasteto - Copy files to any frecency/project directory without leaving current context
# Usage: pasteto [-g|--go] [-l|--last] [files...] or pt [files...]
# Options:
#   -g, --go    Navigate directly to destination directory after copying
#   -l, --last  Paste directly into last target (_WM_LAST_TARGET) without opening picker
# If no files are passed, opens Waymaker to visually select files in current directory.
pasteto() {
    local go=0
    local use_last=0
    local -a sources=()

    while (( $# > 0 )); do
        case "$1" in
            -g|--go)
                go=1
                shift
                ;;
            -l|--last)
                use_last=1
                shift
                ;;
            --)
                shift
                sources+=("$@")
                break
                ;;
            -*)
                if [[ "$1" =~ ^-[gl]+$ ]]; then
                    [[ "$1" == *g* ]] && go=1
                    [[ "$1" == *l* ]] && use_last=1
                    shift
                else
                    sources+=("$1")
                    shift
                fi
                ;;
            *)
                sources+=("$1")
                shift
                ;;
        esac
    done

    # 1. Visual selection if no arguments passed
    if (( ${#sources} == 0 )); then
        local raw_items
        raw_items=$(wm --no-read 2>/dev/null)
        [[ -z "$raw_items" ]] && return 0
        local -a lines=("${(@f)raw_items}")
        for l in "${lines[@]}"; do
            [[ -n "$l" ]] && sources+=("$l")
        done
    fi

    if (( ${#sources} == 0 )); then
        echo "pasteto: No file selected."
        return 1
    fi

    # 2. Check that all source items exist
    local src
    for src in "${sources[@]}"; do
        if [[ ! -e "$src" && ! -L "$src" ]]; then
            echo "pasteto: File not found: $src"
            return 1
        fi
    done

    # 3. Resolve destination directory (picker or cached last target)
    local target_dir=""
    if (( use_last )); then
        target_dir="${_WM_LAST_TARGET:-$_MM_LAST_TARGET}"
        if [[ -z "$target_dir" ]]; then
            echo "pasteto: No previous target recorded (_WM_LAST_TARGET is empty)."
            return 1
        fi
    else
        target_dir=$(wm list --dirs 2>/dev/null | wm -o jump header.content="PASTE TO (Choose Destination)")
        [[ -z "$target_dir" ]] && return 0
    fi

    target_dir="${target_dir%%$'\n'*}"
    target_dir="${target_dir/#\~/$HOME}"
    target_dir=$(realpath "$target_dir" 2>/dev/null || echo "$target_dir")
    if [[ -f "$target_dir" ]]; then
        target_dir="${target_dir:h}"
    fi

    if [[ ! -d "$target_dir" ]]; then
        echo "pasteto: Invalid target directory: $target_dir"
        _WM_LAST_TARGET=""
        _MM_LAST_TARGET=""
        return 1
    fi

    # 4. Perform copy
    cp -a -- "${sources[@]}" "$target_dir/" || return 1
    echo "✓ ${#sources[@]} item(s) copied to $target_dir"

    # Cache last target
    _WM_LAST_TARGET="$target_dir"
    _MM_LAST_TARGET="$target_dir"

    # 5. Automatically boost destination in frecency
    wm add "$target_dir" >/dev/null 2>&1 &!

    # 6. Navigate if -g / --go requested
    if (( go )); then
        cd "$target_dir" || return 1
    fi
}

# moveto - Move files to any frecency/project directory without leaving current context
# Usage: moveto [-g|--go] [-l|--last] [files...] or mt [files...]
# Options:
#   -g, --go    Navigate directly to destination directory after moving
#   -l, --last  Move directly into last target (_MM_LAST_TARGET) without opening picker
# If no files are passed, opens Waymaker to visually select files in current directory.
moveto() {
    local go=0
    local use_last=0
    local -a sources=()

    while (( $# > 0 )); do
        case "$1" in
            -g|--go)
                go=1
                shift
                ;;
            -l|--last)
                use_last=1
                shift
                ;;
            --)
                shift
                sources+=("$@")
                break
                ;;
            -*)
                if [[ "$1" =~ ^-[gl]+$ ]]; then
                    [[ "$1" == *g* ]] && go=1
                    [[ "$1" == *l* ]] && use_last=1
                    shift
                else
                    sources+=("$1")
                    shift
                fi
                ;;
            *)
                sources+=("$1")
                shift
                ;;
        esac
    done

    # 1. Visual selection if no arguments passed
    if (( ${#sources} == 0 )); then
        local raw_items
        raw_items=$(wm --no-read 2>/dev/null)
        [[ -z "$raw_items" ]] && return 0
        local -a lines=("${(@f)raw_items}")
        for l in "${lines[@]}"; do
            [[ -n "$l" ]] && sources+=("$l")
        done
    fi

    if (( ${#sources} == 0 )); then
        echo "moveto: No file selected."
        return 1
    fi

    # 2. Check that all source items exist
    local src
    for src in "${sources[@]}"; do
        if [[ ! -e "$src" && ! -L "$src" ]]; then
            echo "moveto: File not found: $src"
            return 1
        fi
    done

    # 3. Resolve destination directory (picker or cached last target)
    local target_dir=""
    if (( use_last )); then
        target_dir="${_WM_LAST_TARGET:-$_MM_LAST_TARGET}"
        if [[ -z "$target_dir" ]]; then
            echo "moveto: No previous target recorded (_WM_LAST_TARGET is empty)."
            return 1
        fi
    else
        target_dir=$(wm list --dirs 2>/dev/null | wm -o jump header.content="MOVE TO (Choose Destination)")
        [[ -z "$target_dir" ]] && return 0
    fi

    target_dir="${target_dir%%$'\n'*}"
    target_dir="${target_dir/#\~/$HOME}"
    target_dir=$(realpath "$target_dir" 2>/dev/null || echo "$target_dir")
    if [[ -f "$target_dir" ]]; then
        target_dir="${target_dir:h}"
    fi

    if [[ ! -d "$target_dir" ]]; then
        echo "moveto: Invalid target directory: $target_dir"
        _WM_LAST_TARGET=""
        _MM_LAST_TARGET=""
        return 1
    fi

    # 4. Perform move
    mv -- "${sources[@]}" "$target_dir/" || return 1
    echo "✓ ${#sources[@]} item(s) moved to $target_dir"

    # Cache last target
    _WM_LAST_TARGET="$target_dir"
    _MM_LAST_TARGET="$target_dir"

    # 5. Automatically boost destination in frecency
    wm add "$target_dir" >/dev/null 2>&1 &!

    # 6. Navigate if -g / --go requested
    if (( go )); then
        cd "$target_dir" || return 1
    fi
}

alias pt='pasteto' 2>/dev/null
alias ptg='pasteto -g' 2>/dev/null
alias ptl='pasteto -l' 2>/dev/null
alias mt='moveto' 2>/dev/null
alias mtg='moveto -g' 2>/dev/null
alias mtl='moveto -l' 2>/dev/null


# ─────────────────────────────────────────────────────────────────────────────
# AI Agent Worktree & Waymaker Orchestration
# ─────────────────────────────────────────────────────────────────────────────
# Note: 'awt', 'awc', 'awp', and 'awtc' are now standalone global executables
# managed in the dedicated dotfiles package 'awt' (~/.local/bin/awt).
