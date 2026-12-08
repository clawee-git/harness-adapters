#!/bin/sh
cd "$(dirname "$0")/.."
bad="$(grep -n '^[[:space:]]*rm -rf' adapters/*/smoke_test.sh | grep -v 'rm -rf "\$tmp[/"]')"
if [ -n "$bad" ]; then
  printf 'rm -rf outside a mktemp dir:\n%s\n' "$bad" >&2
  exit 1
fi
echo "ok   rm targets"
