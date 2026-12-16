#!/usr/bin/env bash
# Syntax checks plus the real fzf pipeline. No live shell needed.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

if ! command -v fzf >/dev/null 2>&1; then
    echo "smoke: skipped (fzf not installed)"
    exit 0
fi

for f in boot.sh cmdcomplete.bash install.sh uninstall.sh tests/smoke.sh tests/install-test.sh; do
    bash -n "$f" || { echo "smoke: FAIL syntax in $f"; exit 1; }
done

# Sourcing must define the helper without a line editor present.
( . ./cmdcomplete.bash; declare -f cmdcomplete-edit >/dev/null ) \
    || { echo "smoke: FAIL cmdcomplete-edit is not defined"; exit 1; }

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

printf 'git commit -m \ngit status -sb\ngit push\n' > "$tmp"
out="$(tr -d '\r' < "$tmp" | cat -n | fzf --filter='status' --delimiter='\t')"
out="${out#*$'\t'}"
if [ "$out" != "git status -sb" ]; then
    echo "smoke: FAIL pipeline returned [$out]"
    exit 1
fi

printf 'git status -sb\r\n' > "$tmp"
out="$(tr -d '\r' < "$tmp" | cat -n | fzf --filter='status' --delimiter='\t')"
out="${out#*$'\t'}"
if [ "$out" != "git status -sb" ]; then
    echo "smoke: FAIL CRLF leaked into [$out]"
    exit 1
fi

echo "smoke: ok"
