#!/usr/bin/env bash
# cmdcomplete installer.
#
#   curl -fsSL https://raw.githubusercontent.com/Jay-prakash120/cmdcomplete/main/install.sh | bash
#
# Lazy mode (skip every prompt):  ... | bash -s -- -y
#
# or, from a clone:
#
#   ./install.sh
#
# Options:
#   -y, --yes          non-interactive: accept all defaults, ask nothing
#   --interactive      ask before installing, and offer a ready-to-use shell
#                      at the end (this is the default in a real terminal)
#   --skip-fzf-install do not auto-install fzf when it is missing
#
# Environment:
#   CMDCOMPLETE_HOME          install directory     (default: ~/.cmdcomplete)
#   CMDCOMPLETE_BASHRC        rc file to edit       (default: ~/.bashrc)
#   CMDCOMPLETE_REPO          github owner/repo     (default: Jay-prakash120/cmdcomplete)
#   CMDCOMPLETE_BRANCH        branch to download    (default: main)
#   CMDCOMPLETE_RAW           override the raw URL base
#   CMDCOMPLETE_INTERACTIVE=1 force prompts, read from stdin (mainly for tests)
#   CMDCOMPLETE_YES=1         same as --yes
#   CMDCOMPLETE_SKIP_FZF_INSTALL=1  same as --skip-fzf-install
#
# Re-running upgrades the script in place. command_list.txt is never overwritten.

set -euo pipefail

REPO="${CMDCOMPLETE_REPO:-Jay-prakash120/cmdcomplete}"
BRANCH="${CMDCOMPLETE_BRANCH:-main}"
RAW="${CMDCOMPLETE_RAW:-https://raw.githubusercontent.com/$REPO/$BRANCH}"

HOME_DIR="${CMDCOMPLETE_HOME:-$HOME/.cmdcomplete}"
SCRIPT="$HOME_DIR/cmdcomplete.bash"
LIST="$HOME_DIR/command_list.txt"
BASHRC="${CMDCOMPLETE_BASHRC:-$HOME/.bashrc}"

MARK_BEGIN='# >>> cmdcomplete >>>'
MARK_END='# <<< cmdcomplete <<<'

ASSUME_YES="${CMDCOMPLETE_YES:-0}"
FORCE_INTERACTIVE="${CMDCOMPLETE_INTERACTIVE:-}"
FORCE_NO_INTERACTIVE=0
SKIP_FZF_INSTALL="${CMDCOMPLETE_SKIP_FZF_INSTALL:-0}"

info() { printf '  %s\n' "$*"; }
warn() { printf '  warning: %s\n' "$*" >&2; }
die()  { printf 'cmdcomplete: %s\n' "$*" >&2; exit 1; }

usage() {
    printf 'usage: install.sh [--yes] [--interactive]\n\n'
    printf 'Installs cmdcomplete into %s and adds a block to %s.\n' "$HOME_DIR" "$BASHRC"
    printf 'Shows progress as a percentage, then a quick tip to use it instantly.\n\n'
    printf '  -y, --yes       non-interactive: accept defaults, ask nothing\n'
    printf '  --interactive   prompt before installing and offer a ready shell after\n'
    printf '  --skip-fzf-install  do not auto-install fzf when it is missing\n'
    printf 'See the environment variables at the top of this file.\n'
}

for arg in "$@"; do
    case "$arg" in
        -h|--help) usage; exit 0 ;;
        -y|--yes)
            ASSUME_YES=1
            FORCE_NO_INTERACTIVE=1
            ;;
        --interactive)
            FORCE_INTERACTIVE=1
            ASSUME_YES=0
            FORCE_NO_INTERACTIVE=0
            ;;
        --skip-fzf-install)
            SKIP_FZF_INSTALL=1
            ;;
        *)
            printf 'cmdcomplete: unknown option: %s\n' "$arg" >&2
            usage >&2
            exit 2
            ;;
    esac
done

[ -n "${BASH_VERSION:-}" ] || die "run this with bash, not sh"

# Interactive only when a human can actually answer:
#   --yes / CMDCOMPLETE_YES=1 / CMDCOMPLETE_INTERACTIVE=0 -> never prompt
#   --interactive / CMDCOMPLETE_INTERACTIVE=1            -> always prompt (stdin)
#   stdin and stdout are both terminals                   -> prompt (stdin)
#   stdout is a terminal (curl | bash: stdin is the script) -> prompt via /dev/tty
# Otherwise (tests, CI, redirected output) run unattended with the defaults.
INTERACTIVE=0
USE_TTY=0
if [ "$ASSUME_YES" = "1" ] || [ "$FORCE_NO_INTERACTIVE" = "1" ]; then
    INTERACTIVE=0
elif [ "$FORCE_INTERACTIVE" = "1" ]; then
    INTERACTIVE=1
elif [ "$FORCE_INTERACTIVE" = "0" ]; then
    INTERACTIVE=0
elif [ -t 0 ] && [ -t 1 ]; then
    INTERACTIVE=1
elif [ -t 1 ] && [ -r /dev/tty ] && [ -w /dev/tty ]; then
    INTERACTIVE=1
    USE_TTY=1
fi

# Ask a yes/no question. $1 = prompt, $2 = default (y or n).
# Returns 0 for yes, 1 for no. EOF (or an unanswered prompt) takes the default.
ask_yes_no() {
    local prompt="$1" default="${2:-y}" reply=""
    local tries=0
    while [ "$tries" -lt 3 ]; do
        printf '%s' "$prompt"
        reply=""
        if [ "$USE_TTY" = "1" ]; then
            IFS= read -r reply < /dev/tty || true
        else
            IFS= read -r reply || true
            # A piped answer has no echoed newline; a terminal answer does.
            [ -t 0 ] || printf '\n'
        fi
        reply="$(printf '%s' "$reply" | tr '[:upper:]' '[:lower:]')"
        case "$reply" in
            "") [ "$default" = "y" ] && return 0 || return 1 ;;
            y|yes) return 0 ;;
            n|no) return 1 ;;
            *) tries=$((tries + 1)) ;;
        esac
    done
    [ "$default" = "y" ] && return 0 || return 1
}

# --- fzf auto-install -------------------------------------------------------
# First supported package manager on PATH, printed for install_fzf below.
# Termux's pkg must win there (Termux is not root and has no sudo flow);
# elsewhere pkg means FreeBSD and needs privileges.
detect_fzf_manager() {
    case "${PREFIX:-}" in *com.termux*) have_termux=1 ;; *) have_termux=0 ;; esac
    if { [ -n "${TERMUX_VERSION:-}" ] || [ "$have_termux" = "1" ]; } \
        && command -v pkg >/dev/null 2>&1; then
        printf 'pkg\n'; return 0
    fi
    if command -v apt-get >/dev/null 2>&1; then printf 'apt-get\n'; return 0; fi
    if command -v dnf >/dev/null 2>&1; then printf 'dnf\n'; return 0; fi
    if command -v yum >/dev/null 2>&1; then printf 'yum\n'; return 0; fi
    if command -v pacman >/dev/null 2>&1; then printf 'pacman\n'; return 0; fi
    if command -v apk >/dev/null 2>&1; then printf 'apk\n'; return 0; fi
    if command -v brew >/dev/null 2>&1; then printf 'brew\n'; return 0; fi
    if command -v pkg >/dev/null 2>&1; then printf 'pkg\n'; return 0; fi
    if command -v zypper >/dev/null 2>&1; then printf 'zypper\n'; return 0; fi
    if command -v xbps-install >/dev/null 2>&1; then printf 'xbps-install\n'; return 0; fi
    if command -v scoop >/dev/null 2>&1; then printf 'scoop\n'; return 0; fi
    if command -v choco >/dev/null 2>&1; then printf 'choco\n'; return 0; fi
    return 1
}

# Run a command with privileges when needed. Unattended runs use "sudo -n"
# so a missing/password-protected sudo fails fast instead of hanging on a
# password prompt nobody can answer.
privileged() {
    if [ "${EUID:-1}" -eq 0 ]; then
        "$@"
        return $?
    fi
    command -v sudo >/dev/null 2>&1 || return 1
    if [ "$INTERACTIVE" = "1" ]; then
        sudo "$@"
    else
        sudo -n "$@"
    fi
}

install_fzf() {
    case "$1" in
        apt-get)      privileged apt-get update && privileged apt-get install -y fzf ;;
        dnf)          privileged dnf install -y fzf ;;
        yum)          privileged yum install -y fzf ;;
        pacman)       privileged pacman -S --noconfirm --needed fzf ;;
        apk)          privileged apk add --no-cache fzf ;;
        brew)         brew install fzf ;;
        pkg)
            case "${PREFIX:-}" in *com.termux*) pkg install -y fzf ;; *)
                if [ -n "${TERMUX_VERSION:-}" ]; then pkg install -y fzf; else privileged pkg install -y fzf; fi ;;
            esac
            ;;
        zypper)       privileged zypper install -y fzf ;;
        xbps-install) privileged xbps-install -y fzf ;;
        scoop)        scoop install fzf ;;
        choco)        choco install fzf -y ;;
        *)            return 1 ;;
    esac
}

# Show one progress step: a percentage plus a 20-character bar.
step() {
    local pct="$1" msg="$2"
    local filled=$(( pct / 5 )) empty=$(( 20 - pct / 5 )) bar_filled="" bar_empty=""
    printf -v bar_filled '%*s' "$filled" ''
    printf -v bar_empty '%*s' "$empty" ''
    bar_filled=${bar_filled// /#}
    bar_empty=${bar_empty// /-}
    printf '[%3d%%] [%s%s] %s\n' "$pct" "$bar_filled" "$bar_empty" "$msg"
}

print_quick_tip() {
    printf '\nQuick tip - use it instantly:\n'
    printf '  source %s\n' "$BASHRC"
    printf '  Then press Space on an empty prompt to pick a command.\n'
    printf '  Edit your list anytime:  cmdcomplete-edit\n'
}

printf 'cmdcomplete installer\n'

if [ "$INTERACTIVE" = "1" ]; then
    if ! ask_yes_no "Install cmdcomplete into $HOME_DIR and update $BASHRC? [Y/n] " y; then
        printf '\nCancelled - nothing changed.\n'
        exit 0
    fi
fi

step 10 "Checking your shell and fzf..."

if [ "${BASH_VERSINFO[0]}" -lt 4 ]; then
    die "bash 4 or newer is required (found $BASH_VERSION). On macOS: brew install bash"
fi

if ! command -v fzf >/dev/null 2>&1; then
    fzf_manager="$(detect_fzf_manager || true)"
    if [ "$SKIP_FZF_INSTALL" = "1" ]; then
        warn "fzf is not installed - skipping auto-install (CMDCOMPLETE_SKIP_FZF_INSTALL=1)."
        warn "install it manually: https://github.com/junegunn/fzf#installation"
    elif [ -z "$fzf_manager" ]; then
        warn "fzf is not installed - no supported package manager found."
        warn "install it manually: https://github.com/junegunn/fzf#installation"
    else
        do_install_fzf=0
        if [ "$INTERACTIVE" = "1" ]; then
            if ask_yes_no "fzf is not installed. Install it now using $fzf_manager? [Y/n] " y; then
                do_install_fzf=1
            fi
        else
            do_install_fzf=1
        fi
        if [ "$do_install_fzf" = "1" ]; then
            info "Installing fzf with $fzf_manager..."
            if install_fzf "$fzf_manager" && command -v fzf >/dev/null 2>&1; then
                info "installed fzf: $(command -v fzf)"
            else
                warn "could not install fzf automatically."
                warn "install it manually: https://github.com/junegunn/fzf#installation"
            fi
        else
            warn "fzf is not installed - the picker needs it."
            warn "install it manually: https://github.com/junegunn/fzf#installation"
        fi
    fi
fi

# Download $1 to stdout, with the transfer percentage on stderr -- so the
# caller's "> file" redirect captures only the file contents, never the meter.
fetch() {
    if command -v curl >/dev/null 2>&1; then
        curl -fL --progress-bar "$1"
    elif command -v wget >/dev/null 2>&1; then
        wget -O- "$1"
    else
        die "curl or wget is required to download the files"
    fi
}

byte_count() { wc -c < "$1" | tr -d '[:space:]'; }

# Piped through curl there is no repo on disk, so download instead of copying.
src_dir=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
    src_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

have_local=0
if [ -n "$src_dir" ] && [ -f "$src_dir/cmdcomplete.bash" ] && [ -f "$src_dir/example.command_list.txt" ]; then
    have_local=1
fi

mkdir -p "$HOME_DIR"

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

step 30 "Installing $SCRIPT..."

if [ "$have_local" -eq 1 ]; then
    cp "$src_dir/cmdcomplete.bash" "$tmp"
else
    info "Downloading cmdcomplete.bash..."
    fetch "$RAW/cmdcomplete.bash" > "$tmp"
fi

[ -s "$tmp" ] || die "downloaded cmdcomplete.bash is empty"
mv "$tmp" "$SCRIPT"
info "installed $SCRIPT"
if [ "$have_local" -eq 0 ]; then
    info "downloaded cmdcomplete.bash (100%, $(byte_count "$SCRIPT") bytes)"
fi

step 50 "Preparing your command list..."

if [ -f "$LIST" ]; then
    info "kept existing $LIST"
else
    if [ "$have_local" -eq 1 ]; then
        cp "$src_dir/example.command_list.txt" "$LIST"
    else
        info "Downloading example.command_list.txt..."
        fetch "$RAW/example.command_list.txt" > "$LIST"
        info "downloaded example.command_list.txt (100%, $(byte_count "$LIST") bytes)"
    fi
    info "created $LIST (edit it to add your commands)"
fi

step 75 "Updating $BASHRC..."

mkdir -p "$(dirname "$BASHRC")"
[ -f "$BASHRC" ] || : > "$BASHRC"

tmp="$(mktemp)"
awk -v b="$MARK_BEGIN" -v e="$MARK_END" '
    $0 == b { skip = 1; next }
    $0 == e { skip = 0; next }
    !skip
' "$BASHRC" > "$tmp"

{
    printf '\n%s\n' "$MARK_BEGIN"
    printf '# Space on an empty prompt opens the saved-command picker (fzf).\n'
    printf '[ -f "%s" ] && . "%s"\n' "$SCRIPT" "$SCRIPT"
    printf '%s\n' "$MARK_END"
} >> "$tmp"

mv "$tmp" "$BASHRC"
info "updated $BASHRC"

step 100 "Done."
print_quick_tip

if [ "$INTERACTIVE" = "1" ]; then
    if ask_yes_no 'Launch a new shell with cmdcomplete ready now? [y/N] ' n; then
        printf '\nStarting a new shell - press Space on an empty prompt to try it.\n'
        # The installer ran as a child; only a fresh shell can inherit the
        # updated rc file, so replace this process with one.
        trap - EXIT
        exec bash --rcfile "$BASHRC" -i
    fi
fi
