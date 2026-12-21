#!/bin/sh
set -eu
command -v jq >/dev/null 2>&1 || { echo "jq is required: install jq, then run install.sh again" >&2; exit 1; }
dir="$(cd "$(dirname "$0")" && pwd)"
settings="${CLAUDE_SETTINGS:-$HOME/.claude/settings.json}"

shquote() {
  case "$1" in
    "") printf "''" ;;
    *[!abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_@%+=:,./-]*) printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\"'\"'/g")" ;;
    *) printf '%s' "$1" ;;
  esac
}

for path in "$settings" .claude/settings.json .claude/settings.local.json; do
  on="$(jq -r '[(. // {}) | (.enabledPlugins // {}) | to_entries[] | select(.value == true and (.key | split("@")[0]) == "clawee") | .key] | sort | join(", ")' "$path" 2>/dev/null)" || continue
  if [ -n "$on" ]; then
    echo "the clawee plugin is enabled in $path ($on): it already carries these hooks and the MCP server; install.sh not run" >&2
    exit 1
  fi
done
echo "note: managed settings and other projects' .claude/ settings are not checked for the clawee plugin" >&2
mkdir -p "$(dirname "$settings")"
[ -f "$settings" ] || printf '{}\n' > "$settings"
cp -n "$settings" "$settings.clawee-bak" 2>/dev/null || true
next="$settings.clawee-tmp.$$"
if ! jq --arg q "$(shquote "$dir/hook.sh")" --arg l "$dir/hook.sh" '
  reduce ("Notification", "Stop", "UserPromptSubmit", "SessionStart", "SessionEnd") as $ev (. // {};
    ($q + " " + $ev) as $cmd | ($l + " " + $ev) as $legacy
    | .hooks[$ev] = ((.hooks[$ev] // [])
      | map(if has("hooks") then .hooks |= map(if .command == $legacy then .command = $cmd else . end) else . end))
    | if any(.hooks[$ev][] | (.hooks // [])[]; .command == $cmd) then .
      else .hooks[$ev] += [{hooks: [{type: "command", command: $cmd}]}] end)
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
echo "clawee hooks installed into $settings"
sh "$dir/pty-prompt.sh" install
claude="${CLAUDE_BIN:-claude}"
marker="$settings.clawee-mcp"
if ! command -v "$claude" >/dev/null 2>&1; then
  echo "claude not found: clawee MCP server not registered (run: claude mcp add --scope user clawee -- clawee mcp)"
elif [ -f "$marker" ] && "$claude" mcp get clawee >/dev/null 2>&1; then
  echo "clawee MCP server already registered by this adapter"
elif "$claude" mcp add --scope user clawee -- clawee mcp >/dev/null 2>&1; then
  printf 'claude mcp add --scope user clawee -- clawee mcp\n' > "$marker"
  echo "clawee MCP server registered for Claude Code (user scope)"
else
  echo "clawee MCP server not registered: claude mcp add failed (one named clawee may exist already)"
fi
