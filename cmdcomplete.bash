# ==============================================================================
# cmdcomplete - pick a saved command with fzf from an empty prompt.
#
# ONE trigger: an empty line + Space. Nothing else ever opens the picker.
#   - Space on an empty prompt -> fzf over your command list.
#   - Enter -> the clean command becomes your line (the number is stripped).
#   - Esc   -> picker closes, line stays empty. Press Space again to reopen.
#   - Space anywhere else -> a normal space.
#
# Why empty-line-only: no command starts with a space, so the trigger can never
# fire by accident - not inside quotes, not between arguments, not after a typo.
# After a pick the line is non-empty, so the picker is silent by construction.
#
# Sourced from ~/.bashrc by install.sh.
# ==============================================================================

__CMDCOMPLETE_LIST="${CMDLIST:-$HOME/.cmdcomplete/command_list.txt}"

# Remember our own (absolute) path, so a shell that loaded us can tell when
# the uninstaller has deleted the file underneath it.
__CMDCOMPLETE_SCRIPT=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
    __CMDCOMPLETE_SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
fi

# Insert a literal space at the cursor. Used whenever the trigger does not apply.
__cmdcomplete_space_literal() {
    READLINE_LINE="${READLINE_LINE:0:$READLINE_POINT} ${READLINE_LINE:$READLINE_POINT}"
    READLINE_POINT=$(( READLINE_POINT + 1 ))
}

# The picker. Prints the clean command, or nothing when the user hits Esc.
#   tr -d '\r'   : the list may be CRLF (edited on Windows); a stray \r would
#                  end up inside the command line and break it.
#   cat -n       : line numbers, for spotting a buggy entry.
# The number is stripped below, in shell, rather than via fzf's
# --accept-nth flag: older fzf builds (e.g. Ubuntu's apt fzf 0.44) reject
# --accept-nth as an unknown option, which would break the picker entirely.
__cmdcomplete_pick() {
    [ -r "$__CMDCOMPLETE_LIST" ] || return 0
    local pick
    pick=$(tr -d '\r' < "$__CMDCOMPLETE_LIST" \
        | cat -n \
        | fzf --delimiter='\t')
    printf '%s' "${pick#*$'\t'}"
}

# Open the command list in your editor:  cmdcomplete-edit
# Uses $VISUAL, then $EDITOR, then vi. Left unquoted so values like "code -w" work.
cmdcomplete-edit() {
    local ed="${VISUAL:-${EDITOR:-vi}}"
    $ed "$__CMDCOMPLETE_LIST"
}

# The Space key. This is the whole feature.
__cmdcomplete_space() {
    if [ -n "$READLINE_LINE" ]; then
        __cmdcomplete_space_literal
        return
    fi

    # Uninstalled while this shell stayed open: our binding and functions
    # outlive the uninstaller process, so go back to a literal space.
    if [ -n "${__CMDCOMPLETE_SCRIPT:-}" ] && [ ! -f "$__CMDCOMPLETE_SCRIPT" ]; then
        __cmdcomplete_space_literal
        return
    fi

    local pick
    pick=$(__cmdcomplete_pick)
    [ -n "$pick" ] || return          # Esc: leave the line empty, insert nothing

    READLINE_LINE=$pick
    READLINE_POINT=${#pick}
}

# v1 leftover: an older .bashrc/session may still call this from PROMPT_COMMAND.
# Keeping it defined as a no-op means that stale reference can never error.
__cmdcomplete_rearm() { :; }

# Only interactive shells have a line editor to bind to.
if [[ $- == *i* ]]; then
    bind -x '" ": __cmdcomplete_space'
fi

# If Space ever stops working, restore it with:  bind '" ": self-insert'
