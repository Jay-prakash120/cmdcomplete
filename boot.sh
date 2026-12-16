#!/usr/bin/env bash
printf '+----------------------------------------+\n'
printf '|  %-36s  |\n' 'cmdcomplete installer'
printf '|  %-36s  |\n' 'fetching the full installer...'
printf '+----------------------------------------+\n'
# Light launcher, streamed via curl | bash: bash runs piped input line by
# line, so the TUI box above paints as soon as the first bytes arrive --
# no staring at a blank screen while the full installer downloads. Below,
# fetch install.sh (with download %) and run it with our arguments (-y etc).
set -euo pipefail

repo="${CMDCOMPLETE_REPO:-Jay-prakash120/cmdcomplete}"
branch="${CMDCOMPLETE_BRANCH:-main}"
raw="${CMDCOMPLETE_RAW:-https://raw.githubusercontent.com/$repo/$branch}"
url="$raw/install.sh"

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

printf '  Downloading install.sh...\n'
if command -v curl >/dev/null 2>&1; then
    curl -fL --progress-bar "$url" -o "$tmp" \
        || { printf 'error: could not download the installer from %s\n' "$url" >&2; exit 1; }
elif command -v wget >/dev/null 2>&1; then
    wget -O "$tmp" "$url" \
        || { printf 'error: could not download the installer from %s\n' "$url" >&2; exit 1; }
else
    printf 'error: could not download the installer (curl or wget required)\n' >&2
    exit 1
fi

[ -s "$tmp" ] || { printf 'error: could not download the installer (empty response from %s)\n' "$url" >&2; exit 1; }

status=0
bash "$tmp" "$@" || status=$?
exit "$status"
