#!/bin/sh
set -eu
command -v jq >/dev/null 2>&1 || { echo "jq is required: install jq, then run install.sh again" >&2; exit 1; }
dir="$(cd "$(dirname "$0")" && pwd)"
hooks="${CODEX_HOME:-$HOME/.codex}/hooks.json"

shquote() {
  case "$1" in
    "") printf "''" ;;
    *[!abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_@%+=:,./-]*) printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\"'\"'/g")" ;;
    *) printf '%s' "$1" ;;
  esac
}

mkdir -p "$(dirname "$hooks")"
[ -f "$hooks" ] || printf '{}\n' > "$hooks"
cp -n "$hooks" "$hooks.clawee-bak" 2>/dev/null || true
next="$hooks.clawee-tmp.$$"
if ! jq --arg cmd "$(shquote "$dir/hook.sh") SessionStart" --arg legacy "$dir/hook.sh SessionStart" '
  (. // {}) | .hooks.SessionStart = ((.hooks.SessionStart // [])
    | map(if has("hooks") then .hooks |= map(if .command == $legacy then .command = $cmd else . end) else . end))
  | if any(.hooks.SessionStart[] | (.hooks // [])[]; .command == $cmd) then .
    else .hooks.SessionStart += [{hooks: [{type: "command", command: $cmd, timeout: 20}]}] end
' "$hooks" > "$next"; then
  rm -f "$next"
  exit 1
fi
if ! jq empty "$next" >/dev/null 2>&1; then
  rm -f "$next"
  exit 1
fi
cat "$next" > "$hooks"
rm -f "$next"
echo "clawee SessionStart hook installed into $hooks"
echo "approve it in Codex before it runs: open codex and review the hook in /hooks"
