# cmdcomplete

Pick a saved command with [fzf](https://github.com/junegunn/fzf) from an empty prompt.

Press <kbd>Space</kbd> on an empty line and a searchable list of the commands you
actually use opens. Pick one, press <kbd>Enter</kbd>, and it lands on your prompt
ready to edit or run.

## Requirements

- bash 4 or newer (macOS ships 3.2 — `brew install bash`)
- [fzf](https://github.com/junegunn/fzf#installation) — the installer
  auto-installs it with your package manager (`apt-get`, `dnf`, `pacman`,
  `apk`, `brew`, …) when it's missing; add `--skip-fzf-install` to opt out

## Install

```bash
bash -c "curl -fsSL https://raw.githubusercontent.com/Jay-prakash120/cmdcomplete/main/boot.sh | bash -s -- -y"
```

`boot.sh` is a tiny launcher: it paints the installer TUI box immediately,
downloads the full `install.sh` (with its download %), then runs it — so
you're never staring at a blank screen waiting for the download to start.

That trailing `-y` is lazy mode: every `[Y/n]` prompt is skipped — the
install confirmation, the fzf auto-install question, and the new-shell
offer. Drop `-y` if you want the interactive prompts instead.

### Windows (Command Prompt / PowerShell)

```powershell
powershell -ExecutionPolicy Bypass -c "irm https://raw.githubusercontent.com/Jay-prakash120/cmdcomplete/main/install.ps1 | iex"
```

Run that from `cmd.exe` or PowerShell. It sets up the same integration in
Git Bash (where the picker runs): downloads `cmdcomplete.bash` and a starter
list into `%USERPROFILE%\.cmdcomplete`, adds the marked block to the Git
Bash `~/.bashrc`, and auto-installs `fzf` via winget, scoop, or choco when
it's missing. Then open Git Bash and press Space on an empty prompt.

Open a new terminal (or run `source ~/.bashrc`) and press Space on an empty prompt.

Prefer to read the code before running it? Clone and run the same installer:

```bash
git clone https://github.com/Jay-prakash120/cmdcomplete
cd cmdcomplete
./install.sh
```

The installer copies `cmdcomplete.bash` and a starter list into `~/.cmdcomplete/`
and adds a marked block to `~/.bashrc`. Re-running it upgrades the script in
place and never touches your `command_list.txt`.

Run in a terminal (including WSL), the installer is interactive: it shows
progress as a percentage (`[ 10%]` … `[100%]`, including the download meter
for each file fetched), asks before installing, and
finishes with a quick tip to use it instantly — `source ~/.bashrc`, then press
Space on an empty prompt (`cmdcomplete-edit` opens your list). It also offers
to launch a new shell that is ready to use right away. Answering with the
`curl … | bash` form works too: prompts are read from the terminal, not from
the piped script. For scripts/CI, `./install.sh --yes` runs unattended with
the defaults and asks nothing.

## Use

| Key | What happens |
| --- | --- |
| <kbd>Space</kbd> on an empty prompt | opens the picker |
| <kbd>Enter</kbd> | inserts the picked command |
| <kbd>Esc</kbd> | closes the picker, the line stays empty |
| <kbd>Space</kbd> anywhere else | a normal space |

The trigger only fires on an empty line, so it can never interrupt something you
are typing. After a pick the line is not empty, so the picker stays quiet until
you clear the line again with <kbd>Ctrl</kbd>+<kbd>U</kbd>.

### Why the numbers?

Entries are numbered so a buggy command is easy to spot in the list. The number
is never part of the inserted command — only the text after the tab is inserted.
While the picker is open, typing a number filters the list down to entries whose
number contains it, which is a quick way to reach one you know.

## Editing the list

```bash
cmdcomplete-edit          # opens the list in $VISUAL / $EDITOR
```

or just edit the file directly:

```bash
$EDITOR ~/.cmdcomplete/command_list.txt
```

One command per line. A **trailing space is meaningful**: `git commit -m ` with
the space leaves the cursor ready to type the message.

Point it somewhere else with `$CMDLIST`:

```bash
export CMDLIST=~/notes/commands.txt
```

`cmdcomplete-edit` follows `$CMDLIST`, so it always opens the list you are
actually using.

## Uninstall

```bash
curl -fsSL https://raw.githubusercontent.com/Jay-prakash120/cmdcomplete/main/uninstall.sh | bash
```

Your `command_list.txt` is kept. Add `--purge` to remove `~/.cmdcomplete/` too:

```bash
curl -fsSL https://raw.githubusercontent.com/Jay-prakash120/cmdcomplete/main/uninstall.sh | bash -s -- --purge
```

From a clone, just run `./uninstall.sh [--purge]`.

Terminals that are already open keep the Space binding in memory, so open a
new terminal — or run `bind '" ": self-insert'` in the old one. (Even without
that, Space falls back to a literal space once the script file is gone.)

## How it works

`cmdcomplete.bash` binds the Space key with `bind -x` and edits the readline
buffer through `READLINE_LINE` / `READLINE_POINT`, which is why a picked command
lands on the prompt instead of being printed to the screen. The picker itself is
one pipeline:

```bash
pick=$(tr -d '\r' < "$list" | cat -n | fzf --delimiter='\t')
clean=${pick#*$'\t'}   # drop the number prefix; the command is what remains
```

`tr -d '\r'` keeps CRLF lists safe, `cat -n` adds the numbers, and the shell
strips the number-and-tab prefix from fzf's output. Stripping it in shell —
rather than with fzf's `--accept-nth` flag — keeps the picker working on
older fzf builds (such as Ubuntu's apt `fzf` 0.44) that reject that flag.

## Tests

```bash
bash tests/smoke.sh      # syntax checks + the real fzf pipeline
bash tests/install-test.sh   # install, upgrade, uninstall in a temp HOME
```

On Windows, the PowerShell installer test:

```powershell
powershell -ExecutionPolicy Bypass -File tests/install-ps-test.ps1
```

## Roadmap

- zsh and PowerShell widgets over the same fzf pipeline
- docs site and a demo recording

## Credits

Built on [fzf](https://github.com/junegunn/fzf) by Junegunn Choi. The picker is a
thin bash wrapper around it.

## License

MIT
