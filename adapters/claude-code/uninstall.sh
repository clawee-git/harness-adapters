#!/bin/sh
set -eu
command -v jq >/dev/null 2>&1 || { echo "jq is required: install jq, then run uninstall.sh again" >&2; exit 1; }
dir="$(cd "$(dirname "$0")" && pwd)"
settings="${CLAUDE_SETTINGS:-$HOME/.claude/settings.json}"

shquote() {
  case "$1" in
    "") printf "''" ;;
    *[!abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_@%+=:,./-]*) printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\"'\"'/g")" ;;
    *) printf '%s' "$1" ;;
  esac
}

sh "$dir/pty-prompt.sh" remove
claude="${CLAUDE_BIN:-claude}"
marker="$settings.clawee-mcp"
if [ ! -f "$marker" ]; then
  :
elif ! command -v "$claude" >/dev/null 2>&1; then
  echo "claude not found: clawee MCP server left registered"
elif ! "$claude" mcp get clawee >/dev/null 2>&1; then
  rm -f "$marker"
  echo "clawee MCP server already removed from Claude Code"
elif "$claude" mcp remove --scope user clawee >/dev/null 2>&1; then
  rm -f "$marker"
  echo "clawee MCP server removed from Claude Code"
else
  echo "clawee MCP server not removed: claude mcp remove --scope user clawee failed"
fi
[ -f "$settings" ] || exit 0
next="$settings.clawee-tmp.$$"
if ! jq --arg q "$(shquote "$dir/hook.sh")" --arg l "$dir/hook.sh" '
  (. // {}) | if has("hooks") then
    reduce ("Notification", "Stop", "UserPromptSubmit", "SessionStart", "SessionEnd") as $ev (.;
      [(.hooks[$ev] // [])[] | .hooks = [(.hooks // [])[] | select(.command | IN($q + " " + $ev, $l + " " + $ev) | not)] | select(.hooks | length > 0)] as $kept
      | if ($kept | length) > 0 then .hooks[$ev] = $kept else del(.hooks[$ev]) end)
    | if (.hooks | length) == 0 then del(.hooks) else . end
  else . end
' "$settings" > "$next"; then
  rm -f "$next"
  exit 1
fi
if ! jq empty "$next" >/dev/null 2>&1; then
  rm -f "$next"
  exit 1
fi
cat "$next" > "$settings"
rm -f "$next"
echo "clawee hooks removed from $settings"
