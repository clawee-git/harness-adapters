#!/bin/sh
set -eu
dir="${CLAWEE_PTY_PROMPT_DIR:-$HOME/.clawee/pty-prompt}"
file="$dir/claude-code.json"
want='{"paste":"bracketed","submit":"enter"}'
case "${1:-}" in
  install)
    mkdir -p "$dir"
    printf '%s\n' "$want" > "$file"
    echo "clawee pty-prompt declaration written to $file"
    ;;
  remove)
    if [ -f "$file" ] && [ "$(cat "$file")" = "$want" ]; then
      rm -f "$file"
      echo "clawee pty-prompt declaration removed from $file"
    fi
    ;;
  *)
    echo "usage: pty-prompt.sh install|remove" >&2
    exit 2
    ;;
esac
