shquote() {
  case "$1" in
    "") printf "''" ;;
    *[!abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_@%+=:,./-]*) printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\"'\"'/g")" ;;
    *) printf '%s' "$1" ;;
  esac
}

owned() {
  jq -e --arg q "$(shquote "$2/hook.sh")" --arg l "$2/hook.sh" '
    [(. // {}) | (.hooks // {})[][] | .hooks // [] | .[] | .command] | sort
    | . == [$q + " SessionEnd", $q + " SessionStart"] or . == [$l + " SessionEnd", $l + " SessionStart"]
  ' "$1" >/dev/null 2>&1
}
