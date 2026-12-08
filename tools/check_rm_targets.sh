#!/bin/sh
cd "$(dirname "$0")/.."
files="${1:-adapters}"
bad="$(grep -nE '(^|[[:space:];&|(])rm[[:space:]]+(.*[[:space:]])?(-[A-Za-z]*[rR][A-Za-z]*|--recursive)([[:space:]]|$)' "$files"/*/smoke_test.sh | grep -vE 'rm -[A-Za-z]+ "\$tmp[/"][^ ]*$' | grep -vE "printf|want=")"
dots="$(grep -nE '(^|[[:space:];&|(])rm[[:space:]]+(.*[[:space:]])?(-[A-Za-z]*[rR][A-Za-z]*|--recursive)([[:space:]]|$).*\.\.' "$files"/*/smoke_test.sh)"
if [ -n "$bad$dots" ]; then
  printf 'recursive rm outside a mktemp dir:\n%s\n%s\n' "$bad" "$dots" >&2
  exit 1
fi
echo "ok   rm targets"
