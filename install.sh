#!/usr/bin/env bash
# cmdcomplete installer.
#
#   curl -fsSL https://raw.githubusercontent.com/Jay-prakash120/cmdcomplete/main/install.sh | bash
#
# or, from a clone:
#
#   ./install.sh
#
# Environment:
#   CMDCOMPLETE_HOME    install directory     (default: ~/.cmdcomplete)
#   CMDCOMPLETE_BASHRC  rc file to edit       (default: ~/.bashrc)
#   CMDCOMPLETE_REPO    github owner/repo     (default: Jay-prakash120/cmdcomplete)
#   CMDCOMPLETE_BRANCH  branch to download    (default: main)
#   CMDCOMPLETE_RAW     override the raw URL base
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

info() { printf '  %s\n' "$*"; }
warn() { printf '  warning: %s\n' "$*" >&2; }
die()  { printf 'cmdcomplete: %s\n' "$*" >&2; exit 1; }

usage() {
    printf 'usage: install.sh\n\n'
    printf 'Installs cmdcomplete into %s and adds a block to %s.\n' "$HOME_DIR" "$BASHRC"
    printf 'See the environment variables at the top of this file.\n'
}

case "${1:-}" in
    -h|--help) usage; exit 0 ;;
esac

[ -n "${BASH_VERSION:-}" ] || die "run this with bash, not sh"

if [ "${BASH_VERSINFO[0]}" -lt 4 ]; then
    die "bash 4 or newer is required (found $BASH_VERSION). On macOS: brew install bash"
fi

if ! command -v fzf >/dev/null 2>&1; then
    warn "fzf is not installed - the picker needs it."
    warn "install it first: https://github.com/junegunn/fzf#installation"
fi

fetch() {
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL "$1"
    elif command -v wget >/dev/null 2>&1; then
        wget -qO- "$1"
    else
        die "curl or wget is required to download the files"
    fi
}

# Piped through curl there is no repo on disk, so download instead of copying.
src_dir=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
    src_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

have_local=0
if [ -n "$src_dir" ] && [ -f "$src_dir/cmdcomplete.bash" ] && [ -f "$src_dir/example.command_list.txt" ]; then
    have_local=1
fi

printf 'cmdcomplete installer\n'

mkdir -p "$HOME_DIR"

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

if [ "$have_local" -eq 1 ]; then
    cp "$src_dir/cmdcomplete.bash" "$tmp"
else
    fetch "$RAW/cmdcomplete.bash" > "$tmp"
fi

[ -s "$tmp" ] || die "downloaded cmdcomplete.bash is empty"
mv "$tmp" "$SCRIPT"
info "installed $SCRIPT"

if [ -f "$LIST" ]; then
    info "kept existing $LIST"
else
    if [ "$have_local" -eq 1 ]; then
        cp "$src_dir/example.command_list.txt" "$LIST"
    else
        fetch "$RAW/example.command_list.txt" > "$LIST"
    fi
    info "created $LIST (edit it to add your commands)"
fi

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

printf '\nDone. Open a new terminal (or run: source %s)\n' "$BASHRC"
printf 'Then press Space on an empty prompt.\n'
