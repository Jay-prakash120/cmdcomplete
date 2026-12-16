#!/usr/bin/env bash
# Install, upgrade and uninstall in a throwaway HOME.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "install-test: FAIL $*"; exit 1; }

run_install()   { HOME="$tmp" CMDCOMPLETE_BASHRC="$tmp/.bashrc" CMDCOMPLETE_SKIP_FZF_INSTALL=1 bash ./install.sh >/dev/null; }
run_uninstall() { HOME="$tmp" CMDCOMPLETE_BASHRC="$tmp/.bashrc" bash ./uninstall.sh "$@" >/dev/null; }

run_install
[ -f "$tmp/.cmdcomplete/cmdcomplete.bash" ] || fail "script not installed"
[ -f "$tmp/.cmdcomplete/command_list.txt" ] || fail "list not seeded"
grep -q '>>> cmdcomplete >>>' "$tmp/.bashrc" || fail "bashrc block missing"

# Progress percentages and the instant-use tip are shown.
out="$tmp/install-out.txt"
HOME="$tmp" CMDCOMPLETE_BASHRC="$tmp/.bashrc" CMDCOMPLETE_SKIP_FZF_INSTALL=1 bash ./install.sh --yes >"$out"
grep -q '\[ 10%\]' "$out" || fail "10% progress step missing"
grep -q '\[100%\]' "$out" || fail "100% progress step missing"
grep -q 'Quick tip' "$out" || fail "quick tip missing"
grep -q 'use it instantly' "$out" || fail "instant-use wording missing"
grep -q "source $tmp/.bashrc" "$out" || fail "tip does not show how to activate instantly"
grep -q 'press Space' "$out" || fail "tip does not explain the Space trigger"
help_out="$(bash ./install.sh --help)"
case "$help_out" in *--yes*) ;; *) fail "--help does not document --yes" ;; esac

# Forced interactive: declining at the first prompt installs nothing.
tmp2="$(mktemp -d)"
printf 'n\n' | HOME="$tmp2" CMDCOMPLETE_BASHRC="$tmp2/.bashrc" CMDCOMPLETE_INTERACTIVE=1 CMDCOMPLETE_SKIP_FZF_INSTALL=1 bash ./install.sh >"$tmp2/out.txt"
[ ! -f "$tmp2/.cmdcomplete/cmdcomplete.bash" ] || fail "declined install wrote the script"
grep -q 'Cancelled' "$tmp2/out.txt" || fail "declined install did not say it was cancelled"
rm -rf "$tmp2"

# Forced interactive: accepting installs, declining the new shell still succeeds.
tmp2="$(mktemp -d)"
printf 'y\nn\n' | HOME="$tmp2" CMDCOMPLETE_BASHRC="$tmp2/.bashrc" CMDCOMPLETE_INTERACTIVE=1 CMDCOMPLETE_SKIP_FZF_INSTALL=1 bash ./install.sh >"$tmp2/out.txt"
[ -f "$tmp2/.cmdcomplete/cmdcomplete.bash" ] || fail "accepted interactive install missing script"
grep -q '\[100%\]' "$tmp2/out.txt" || fail "interactive install missing 100% progress"
grep -q 'Quick tip' "$tmp2/out.txt" || fail "interactive install missing quick tip"
rm -rf "$tmp2"

# Downloading (piped install, no local copy) also shows progress percentages:
# a labelled download line, curl's own 100.0% meter, and a 100% completion line.
case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*) repo_url="file://$(cygpath -m "$PWD")" ;;
    *) repo_url="file://$PWD" ;;
esac
tmp2="$(mktemp -d)"
HOME="$tmp2" CMDCOMPLETE_BASHRC="$tmp2/.bashrc" CMDCOMPLETE_RAW="$repo_url" CMDCOMPLETE_SKIP_FZF_INSTALL=1 \
    bash -c 'cat ./install.sh | bash -s -- --yes' >"$tmp2/out.txt" 2>&1
[ -f "$tmp2/.cmdcomplete/cmdcomplete.bash" ] || fail "piped download install missing script"
grep -q 'Downloading cmdcomplete.bash' "$tmp2/out.txt" || fail "download of cmdcomplete.bash not labelled"
grep -q 'Downloading example.command_list.txt' "$tmp2/out.txt" || fail "download of command list not labelled"
grep -q '100.0%' "$tmp2/out.txt" || fail "curl download progress meter (100.0%) missing"
grep -q 'downloaded cmdcomplete.bash (100%' "$tmp2/out.txt" || fail "download completion line (100%) missing"
rm -rf "$tmp2"

# Lazy one-liner: -y after `--` reaches the piped bash and skips every
# [Y/n] prompt, even when prompts are forced on via the environment.
tmp2="$(mktemp -d)"
HOME="$tmp2" CMDCOMPLETE_BASHRC="$tmp2/.bashrc" CMDCOMPLETE_RAW="$repo_url" \
    CMDCOMPLETE_INTERACTIVE=1 CMDCOMPLETE_SKIP_FZF_INSTALL=1 \
    bash -c 'cat ./install.sh | bash -s -- -y' >"$tmp2/out.txt" 2>&1
[ -f "$tmp2/.cmdcomplete/cmdcomplete.bash" ] || fail "-y lazy install missing script"
grep -q '\[100%\]' "$tmp2/out.txt" || fail "-y lazy install missing 100% progress"
if grep -q '\[Y/n\]' "$tmp2/out.txt"; then fail "-y did not skip the install prompt"; fi
if grep -q '\[y/N\]' "$tmp2/out.txt"; then fail "-y did not skip the new-shell prompt"; fi
rm -rf "$tmp2"
grep -q 'bash -s -- -y' README.md || fail "README does not document the lazy -y one-liner"

# Lightweight boot launcher: its TUI box is the very first output, then it
# downloads install.sh (with a % meter) and runs it, passing -y through.
tmp2="$(mktemp -d)"
HOME="$tmp2" CMDCOMPLETE_BASHRC="$tmp2/.bashrc" CMDCOMPLETE_RAW="$repo_url" \
    CMDCOMPLETE_INTERACTIVE=1 CMDCOMPLETE_SKIP_FZF_INSTALL=1 \
    bash -c 'cat ./boot.sh | bash -s -- -y' >"$tmp2/out.txt" 2>&1
first_line="$(head -n 1 "$tmp2/out.txt")"
case "$first_line" in *-----*) ;; *) fail "boot TUI box is not the first output (got [$first_line])" ;; esac
grep -q '100.0%' "$tmp2/out.txt" || fail "boot download of install.sh has no % meter"
[ -f "$tmp2/.cmdcomplete/cmdcomplete.bash" ] || fail "boot launcher did not run the installer"
if grep -q '\[Y/n\]' "$tmp2/out.txt"; then fail "boot launcher did not pass -y through (prompt shown)"; fi
grep -q '\[100%\]' "$tmp2/out.txt" || fail "boot-launched installer missing 100% progress"
grep -q 'main/boot.sh' README.md || fail "README does not use the boot.sh launcher"
rm -rf "$tmp2"

# Boot failure must also not be a blank screen: TUI first, then the error.
tmp2="$(mktemp -d)"
HOME="$tmp2" CMDCOMPLETE_BASHRC="$tmp2/.bashrc" CMDCOMPLETE_RAW="file:///definitely-not-here-cmdcomplete" \
    bash -c 'cat ./boot.sh | bash -s -- -y' >"$tmp2/out.txt" 2>&1 || true
first_line="$(head -n 1 "$tmp2/out.txt")"
case "$first_line" in *-----*) ;; *) fail "failed boot did not show TUI first (got [$first_line])" ;; esac
grep -q 'could not download' "$tmp2/out.txt" || fail "failed boot did not explain the download failure"
rm -rf "$tmp2"

# Missing fzf is auto-installed via the detected package manager (stubbed
# apt-get/sudo here), and CMDCOMPLETE_SKIP_FZF_INSTALL=1 opts out of that.
# The stub PATH also drops whichever directory provides a real fzf, so the
# "missing" branch runs even on machines that already have fzf.
tmp2="$(mktemp -d)"
stub="$tmp2/bin"
mkdir -p "$stub"
cat > "$stub/apt-get" <<'EOS'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$STUB_LOG"
if [ "${1:-}" = "install" ]; then
    printf '#!/usr/bin/env bash\necho stub fzf\n' > "$STUB_BIN/fzf"
    chmod +x "$STUB_BIN/fzf"
fi
exit 0
EOS
cat > "$stub/sudo" <<'EOS'
#!/usr/bin/env bash
[ "${1:-}" = "-n" ] && shift
exec "$@"
EOS
chmod +x "$stub/apt-get" "$stub/sudo"
fzf_path="$(command -v fzf || true)"
fzf_dir=""
[ -n "$fzf_path" ] && fzf_dir="$(dirname "$fzf_path")"
safe_path=""
case "$fzf_dir" in
    /usr/bin|/bin|/usr/local/bin)
        # fzf shares a core directory with the tools the installer needs, so
        # symlink-farm that directory minus fzf instead of dropping it.
        core_bin="$tmp2/corebin"
        mkdir -p "$core_bin"
        for src in /usr/bin/* /bin/*; do
            [ -e "$src" ] || continue
            name="$(basename "$src")"
            [ "$name" = "fzf" ] && continue
            [ -e "$core_bin/$name" ] || ln -s "$src" "$core_bin/$name" 2>/dev/null || true
        done
        safe_path="$core_bin"
        ;;
    *)
        rest_path="$PATH"
        while [ -n "$rest_path" ]; do
            case "$rest_path" in
                *:* ) dir="${rest_path%%:*}"; rest_path="${rest_path#*:}" ;;
                *) dir="$rest_path"; rest_path="" ;;
            esac
            [ "$dir" = "$fzf_dir" ] || safe_path="${safe_path:+$safe_path:}$dir"
        done
        ;;
esac
bash_bin="$(command -v bash)"
PATH="$stub:$safe_path" HOME="$tmp2" CMDCOMPLETE_BASHRC="$tmp2/.bashrc" \
    STUB_BIN="$stub" STUB_LOG="$tmp2/apt.log" \
    "$bash_bin" ./install.sh --yes >"$tmp2/out.txt" 2>&1
[ -x "$stub/fzf" ] || fail "auto-install did not provide fzf"
grep -q 'install -y fzf' "$tmp2/apt.log" || fail "auto-install did not run: apt-get install -y fzf"
grep -q 'installed fzf' "$tmp2/out.txt" || fail "auto-install success not reported"
rm -f "$stub/fzf"
: > "$tmp2/apt.log"
PATH="$stub:$safe_path" HOME="$tmp2" CMDCOMPLETE_BASHRC="$tmp2/.bashrc" CMDCOMPLETE_SKIP_FZF_INSTALL=1 \
    STUB_BIN="$stub" STUB_LOG="$tmp2/apt.log" \
    "$bash_bin" ./install.sh --yes >"$tmp2/out2.txt" 2>&1
if grep -q 'install -y fzf' "$tmp2/apt.log"; then fail "CMDCOMPLETE_SKIP_FZF_INSTALL=1 still auto-installed fzf"; fi
grep -q 'fzf is not installed' "$tmp2/out2.txt" || fail "skipped auto-install did not warn about missing fzf"
: > "$tmp2/apt.log"
printf 'y\nn\nn\n' | PATH="$stub:$safe_path" HOME="$tmp2" CMDCOMPLETE_BASHRC="$tmp2/.bashrc" \
    CMDCOMPLETE_INTERACTIVE=1 STUB_BIN="$stub" STUB_LOG="$tmp2/apt.log" \
    "$bash_bin" ./install.sh >"$tmp2/out3.txt" 2>&1
[ -f "$tmp2/.cmdcomplete/cmdcomplete.bash" ] || fail "interactive decline of fzf still installs cmdcomplete"
grep -q 'Install it now using apt-get' "$tmp2/out3.txt" || fail "interactive fzf prompt missing"
if grep -q 'install -y fzf' "$tmp2/apt.log"; then fail "declining the fzf prompt still auto-installed fzf"; fi
rm -rf "$tmp2"

# Old fzf (e.g. Ubuntu apt 0.44) rejects --accept-nth: the picker must strip
# the cat -n number itself so every fzf version works. Stub fzf mimics old.
tmp2="$(mktemp -d)"
stub="$tmp2/bin"
mkdir -p "$stub"
cat > "$stub/fzf" <<'EOS'
#!/usr/bin/env bash
for a in "$@"; do
    case "$a" in
        --accept-nth*) printf 'unknown option: %s\n' "$a" >&2; exit 2 ;;
    esac
done
IFS= read -r line || true
printf '%s\n' "$line"
EOS
chmod +x "$stub/fzf"
printf 'git commit -m \ngit status -sb\n' > "$tmp2/list.txt"
out="$(
    PATH="$stub:$PATH"
    CMDLIST="$tmp2/list.txt"
    . ./cmdcomplete.bash
    __cmdcomplete_pick
)" || true
[ "$out" = "git commit -m " ] || fail "picker with old fzf returned [$out] instead of the clean command"
rm -rf "$tmp2"

# Re-running upgrades without duplicating the block or clobbering the list.
printf 'my own command\n' > "$tmp/.cmdcomplete/command_list.txt"
run_install
count="$(grep -c '>>> cmdcomplete >>>' "$tmp/.bashrc")"
[ "$count" -eq 1 ] || fail "bashrc block duplicated ($count copies)"
grep -qx 'my own command' "$tmp/.cmdcomplete/command_list.txt" || fail "list was overwritten"

# Already-open shell: once uninstall deletes the script file, Space in that
# same shell must go back to a literal space instead of opening the picker.
tmp2="$(mktemp -d)"
cp ./cmdcomplete.bash "$tmp2/cmdcomplete.bash"
out="$(
    CMDLIST="$tmp2/no-such-list.txt"
    export CMDLIST
    . "$tmp2/cmdcomplete.bash"
    rm -f "$tmp2/cmdcomplete.bash"
    READLINE_LINE=""; READLINE_POINT=0
    __cmdcomplete_space
    printf '%s' "$READLINE_LINE"
)"
[ "$out" = " " ] || fail "Space still triggers after script deleted in open shell (got [$out])"
rm -rf "$tmp2"

# Uninstall keeps the list, --purge removes it, and warns that shells which
# are already open still hold the binding until restarted or unbound.
HOME="$tmp" CMDCOMPLETE_BASHRC="$tmp/.bashrc" bash ./uninstall.sh >"$tmp/uninstall-out.txt"
grep -q 'new terminal' "$tmp/uninstall-out.txt" || fail "uninstall does not mention opening a new terminal"
grep -q 'self-insert' "$tmp/uninstall-out.txt" || fail "uninstall does not show how to unbind Space in the current shell"
run_uninstall
if grep -q 'cmdcomplete' "$tmp/.bashrc"; then fail "block still in bashrc"; fi
[ -f "$tmp/.cmdcomplete/command_list.txt" ] || fail "list deleted without --purge"
if [ -f "$tmp/.cmdcomplete/cmdcomplete.bash" ]; then fail "script still installed"; fi

run_uninstall --purge
if [ -d "$tmp/.cmdcomplete" ]; then fail "--purge left the directory"; fi

echo "install-test: ok"
