#!/bin/sh
set -eu
command -v jq >/dev/null 2>&1 || { echo "jq is required: install jq, then run uninstall.sh again" >&2; exit 1; }
dir="$(cd "$(dirname "$0")" && pwd)"
hooks="${CODEX_HOME:-$HOME/.codex}/hooks.json"

shquote() {
  case "$1" in
    "") printf "''" ;;
    *[!abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_@%+=:,./-]*) printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\"'\"'/g")" ;;
    *) printf '%s' "$1" ;;
  esac
}

[ -f "$hooks" ] || exit 0
next="$hooks.clawee-tmp.$$"
if ! jq --arg q "$(shquote "$dir/hook.sh") SessionStart" --arg l "$dir/hook.sh SessionStart" '
  (. // {}) | if has("hooks") then
    [(.hooks.SessionStart // [])[] | .hooks = [(.hooks // [])[] | select(.command | IN($q, $l) | not)] | select(.hooks | length > 0)] as $kept
    | if ($kept | length) > 0 then .hooks.SessionStart = $kept else del(.hooks.SessionStart) end
    | if (.hooks | length) == 0 then del(.hooks) else . end
  else . end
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
echo "clawee SessionStart hook removed from $hooks"
