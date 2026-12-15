#!/usr/bin/env bash
# cmdcomplete uninstaller.
#
#   ./uninstall.sh            remove the script and the .bashrc block, keep your list
#   ./uninstall.sh --purge    also delete ~/.cmdcomplete (including command_list.txt)
#
# Piped installs can use:  curl -fsSL <url>/uninstall.sh | bash -s -- --purge

set -euo pipefail

HOME_DIR="${CMDCOMPLETE_HOME:-$HOME/.cmdcomplete}"
BASHRC="${CMDCOMPLETE_BASHRC:-$HOME/.bashrc}"

MARK_BEGIN='# >>> cmdcomplete >>>'
MARK_END='# <<< cmdcomplete <<<'

purge=0
for arg in "$@"; do
    case "$arg" in
        --purge)
            purge=1
            ;;
        -h|--help)
            printf 'usage: uninstall.sh [--purge]\n'
            printf '  --purge  also delete %s, including command_list.txt\n' "$HOME_DIR"
            exit 0
            ;;
        *)
            printf 'uninstall.sh: unknown option: %s\n' "$arg" >&2
            exit 2
            ;;
    esac
done

if [ -f "$BASHRC" ]; then
    tmp="$(mktemp)"
    trap 'rm -f "$tmp"' EXIT
    awk -v b="$MARK_BEGIN" -v e="$MARK_END" '
        $0 == b { skip = 1; next }
        $0 == e { skip = 0; next }
        !skip
    ' "$BASHRC" > "$tmp"
    mv "$tmp" "$BASHRC"
    printf 'removed the cmdcomplete block from %s\n' "$BASHRC"
fi

if [ -f "$HOME_DIR/cmdcomplete.bash" ]; then
    rm -f "$HOME_DIR/cmdcomplete.bash"
    printf 'removed %s\n' "$HOME_DIR/cmdcomplete.bash"
fi

if [ "$purge" -eq 1 ]; then
    rm -rf "$HOME_DIR"
    printf 'removed %s\n' "$HOME_DIR"
else
    printf 'kept %s (use --purge to delete it too)\n' "$HOME_DIR/command_list.txt"
fi

printf '\nNote: terminals that are already open still have cmdcomplete loaded.\n'
printf 'Open a new terminal, or run this in the old one to unbind Space now:\n'
printf "  bind '\" \": self-insert'\n"
