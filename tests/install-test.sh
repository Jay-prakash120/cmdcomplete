#!/usr/bin/env bash
# Install, upgrade and uninstall in a throwaway HOME.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

fail() { echo "install-test: FAIL $*"; exit 1; }

run_install()   { HOME="$tmp" CMDCOMPLETE_BASHRC="$tmp/.bashrc" bash ./install.sh >/dev/null; }
run_uninstall() { HOME="$tmp" CMDCOMPLETE_BASHRC="$tmp/.bashrc" bash ./uninstall.sh "$@" >/dev/null; }

run_install
[ -f "$tmp/.cmdcomplete/cmdcomplete.bash" ] || fail "script not installed"
[ -f "$tmp/.cmdcomplete/command_list.txt" ] || fail "list not seeded"
grep -q '>>> cmdcomplete >>>' "$tmp/.bashrc" || fail "bashrc block missing"

# Re-running upgrades without duplicating the block or clobbering the list.
printf 'my own command\n' > "$tmp/.cmdcomplete/command_list.txt"
run_install
count="$(grep -c '>>> cmdcomplete >>>' "$tmp/.bashrc")"
[ "$count" -eq 1 ] || fail "bashrc block duplicated ($count copies)"
grep -qx 'my own command' "$tmp/.cmdcomplete/command_list.txt" || fail "list was overwritten"

# Uninstall keeps the list, --purge removes it.
run_uninstall
if grep -q 'cmdcomplete' "$tmp/.bashrc"; then fail "block still in bashrc"; fi
[ -f "$tmp/.cmdcomplete/command_list.txt" ] || fail "list deleted without --purge"
if [ -f "$tmp/.cmdcomplete/cmdcomplete.bash" ]; then fail "script still installed"; fi

run_uninstall --purge
if [ -d "$tmp/.cmdcomplete" ]; then fail "--purge left the directory"; fi

echo "install-test: ok"
