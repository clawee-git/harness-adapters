#!/bin/sh
set -eu
command -v jq >/dev/null 2>&1 || { echo "jq is required: install jq, then run install.sh again" >&2; exit 1; }
dir="$(cd "$(dirname "$0")" && pwd)"
. "$dir/ownership.sh"
file="${GROK_HOME:-$HOME/.grok}/hooks/clawee.json"
if [ -e "$file" ] && ! owned "$file" "$dir"; then
  echo "$file was not written by this adapter: left in place, install.sh not run" >&2
  exit 1
fi
mkdir -p "$(dirname "$file")"
next="$file.clawee-tmp.$$"
if ! jq -n --arg h "$(shquote "$dir/hook.sh")" '{hooks: {
  SessionStart: [{hooks: [{type: "command", command: ($h + " SessionStart"), timeout: 10}]}],
  SessionEnd: [{hooks: [{type: "command", command: ($h + " SessionEnd"), timeout: 10}]}]
}}' > "$next"; then
  rm -f "$next"
  exit 1
fi
if ! jq empty "$next" >/dev/null 2>&1; then
  rm -f "$next"
  exit 1
fi
cat "$next" > "$file"
rm -f "$next"
echo "clawee hooks installed as $file"
