# Notes

## Picking a saved command with fzf (16 nov 26)

- `cat -n command_list.txt | fzf` opens a numbered picker. The pick is **printed to stdout** —
  it does not touch the prompt by itself.
- The numbers exist for one reason: find a buggy entry by its number when fzf shows it.
  They must never end up in the command itself.
- `cat -n` separates the number from the text with a **TAB**, which is what makes removing it
  trivial.
- One conflict to remember: IntelliShell already owned `Ctrl+Space`. Two tools on one key
  means neither works — it was uninstalled.
- Design principle that came out of this session: **a trigger that can never fire by accident
  beats a smart trigger.** An empty line is the only state where no command is being typed,
  and no command starts with a space.

## Doubts (resolved)

- *Why does the picked line not appear on my prompt after fzf prints it?* — printing to stdout
  and typing into the prompt are different places. The prompt has to be handed the text by
  the line editor itself (`bind -x` + `READLINE_LINE`), not by a program's output.
