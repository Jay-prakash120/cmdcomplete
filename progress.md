
record a working demo of it: `https://github.com/microsoft/tui-test`
- then opensource on github and post on linkedin.
- ask reddit for review.
- it should work in other shell as well, like: powershell, cmd, zsh
- make the installation with one liner. (For windows, macos, linux, termux)
- add a tips heading where I show my personal usecase of it.
- gif of how to edit the `command_list.txt` file
- make a docs website.
- add this tip: you can also target for a specific suggested command with its number (eg. 1 git commit -m so you can simply type 1 and git commit -m is selected, so remembring the index of a command you use frequently could save few extra clicks and a bit of a time)

make sure to give credits to fzf.

---

# Session 16 nov 26 — v2 written, NOT tested yet

**Progress: 55%** (tool builds and runs; trigger still unverified in a live shell)

## Where it stands

- `cmdcomplete.bash` **v2** exists, `bash -n` clean, pipeline verified with `od -c`
  (output `git commit -m\n` — no `\r`, no line number).
- Trigger, final decision: **empty line + Space**. Nothing else opens the picker.
- IntelliShell uninstalled — `~/.bashrc` block, `$PROFILE` block, binary + `storage.db3` deleted.
- Backups if needed: `~/.bashrc.bak-intellishell`, `$PROFILE.bak-intellishell`.
- `.gitattributes` (`*.bash text eol=lf`) — without it `core.autocrlf=true` rewrites the
  script as CRLF on the other device and every line breaks.

## Test checklist — do this before anything else next session

1. New Git Bash window, empty prompt, press Space → picker, 5 numbered entries.
2. Enter on `git status -sb` → line is exactly that, cursor at the end.
3. Space again → plain space, no picker (line is not empty).
4. `Ctrl+U` then Space → picker again.
5. Picker open, press Esc → line stays empty; Space reopens.
6. Type `git`, then Space → plain space only.

If step 1 fails: `bind '" ": self-insert'` restores a working Space immediately.
Still unproven: that a `bind -x` on Space fires at all inside mintty.

## Why empty-line-only (do not "improve" this without a reason)

- No command starts with a space, so the trigger can never fire inside quotes,
  between arguments, or after a typo.
- It removes state: after a pick the line is non-empty, so the picker is silent
  by construction — no armed flag, no `PROMPT_COMMAND`, no Ctrl+Space.
- Cost, accepted: it is a launcher, not a completion. Wanting the list after
  `git ` means `Ctrl+U` first. Allowing "one word, no space yet" is a one-line change
  if that ever bites.

## Ideas, cheapest first

1. **Trailing space in `command_list.txt` is meaningful** — `git commit -m ` (with the
   space) lands the cursor ready to type. Document it at the top of the file.
2. **`--header='Enter = insert | Esc = cancel'`** — future-you will not remember.
3. **Skip `#` comment lines** before `cat -n`, so the list can have sections like
   `# ---- git ----`. Numbering still matches what is displayed, because `cat -n`
   runs after the filter.
4. **`Ctrl+Y` in the picker = copy instead of insert** — Git Bash already has
   `/dev/clipboard`, and `copy_line_to_clipboard` in `.bashrc` shows the pattern.
5. **`Ctrl+E` in the picker = edit that entry in `$EDITOR` and write it back** to
   `command_list.txt`. This is the real payoff of showing line numbers: pick number
   7, fix the buggy command in place, no hunting. Needs `--bind 'ctrl-e:execute(...)'`
   plus a temp file.
6. **Usage ranking** — append every pick to `~/.cmdcomplete_usage`, then sort the list
   by count before piping to fzf so the commands you actually use float to the top.
7. **Tab on an empty line** could open the picker too — more natural than Space for
   people who learned completion on Tab.
8. **Portable list path** — `${CMDLIST:-$HOME/.cmdcomplete/command_list.txt}` with the
   repo copy as fallback. The hardcoded `/d/Projects/...` dies on termux, macOS, Linux.
9. **Auto-fill the list from `~/.bash_history`** — collect the first word of every
   command, or every command run more than N times, and offer to append it.
10. **Multi-select (`fzf -m`)** to pull in more than one command at once — probably
    useless for a single prompt line, but cheap to try.

## Other shells (from the idea list above, item "should work in other shell as well")

The trigger is a readline feature. zsh has its own line editor (zle) and PowerShell a
different one, so each shell needs its own small widget that calls the *same* fzf
pipeline. The reusable part is:
`tr -d '\r' < list | cat -n | fzf --delimiter='\t' --accept-nth=2`.
Design the install as "one pipeline + a tiny per-shell widget", then the one-liner
installer (also on the idea list) writes the right widget for the detected shell.

## Open doubts

- **16 nov 26**: Does `bind -x '" ": ...'` actually fire in mintty? Untested — this is
  the single risk that decides whether v2 exists or needs another mechanism.
- **16 nov 26**: v1's "don't fire again" rule depended on a shell variable surviving
  between keypresses (never verified). v2 removed the dependency, but an **old session**
  may still have `__cmdcomplete_rearm` in `PROMPT_COMMAND` — kept as a no-op so it
  cannot error. A new window clears it.