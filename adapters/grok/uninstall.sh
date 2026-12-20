#!/bin/sh
set -eu
command -v jq >/dev/null 2>&1 || { echo "jq is required: install jq, then run uninstall.sh again" >&2; exit 1; }
dir="$(cd "$(dirname "$0")" && pwd)"
. "$dir/ownership.sh"
file="${GROK_HOME:-$HOME/.grok}/hooks/clawee.json"
[ -f "$file" ] || exit 0
if ! owned "$file" "$dir"; then
  echo "$file was not written by this adapter: left in place"
  exit 0
fi
rm -f "$file"
echo "clawee hooks removed: $file"
