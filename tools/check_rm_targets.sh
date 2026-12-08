#!/bin/sh
cd "$(dirname "$0")/.."
files="${1:-adapters}"
head="(^|[[:space:];&|(/\\\"'])rm[\"']?[[:space:]]+(.*[[:space:]])?(-[A-Za-z]*[rR][A-Za-z]*|--recursive)([[:space:]]|\$)"
allow1='[[:space:]]*rm -[A-Za-z]+ "\$tmp(/[^" ]*)?"[[:space:]]*'
allow2="[[:space:]]*trap 'rm -rf \"\\\$tmp\"' [A-Z ]+"
bad="$(grep -HnE "$head" "$files"/*/smoke_test.sh | grep -vE "^[^:]+:[0-9]+:($allow1|$allow2)\$")"
dots="$(grep -HnE "$head.*\.\." "$files"/*/smoke_test.sh)"
if [ -n "$bad$dots" ]; then
  printf 'recursive rm outside a mktemp dir:\n%s\n%s\n' "$bad" "$dots" >&2
  exit 1
fi
echo "ok   rm targets"
