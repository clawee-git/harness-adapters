#!/bin/sh
set -eu
out="$1"
drop="$2"
mkdir -p "$out"
IFS=:
for d in $PATH; do
  [ -d "$d" ] || continue
  ln -s "$d"/* "$out/" 2>/dev/null || true
done
rm -f "$out/$drop"
printf '%s\n' "$out"
