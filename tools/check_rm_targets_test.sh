#!/bin/sh
set -u
here="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
status=0
try() {
  mkdir -p "$tmp/a/x"
  printf '%s\n' "$2" > "$tmp/a/x/smoke_test.sh"
  sh "$here/check_rm_targets.sh" "$tmp/a" >/dev/null 2>&1
  got=$?
  if [ "$got" != "$1" ]; then printf 'FAIL rm-check: %s -> %s\n' "$2" "$got"; status=1; fi
}
try 0 'rm -rf "$tmp/home/.clawee"'
try 0 'rm -f "$HOME/x"'
try 1 'rm -rf "$HOME/.clawee"'
try 1 'rm -fr "$HOME/.clawee"'
try 1 'rm -r -f "$HOME/.clawee"'
try 1 'true && rm -rf "$HOME/.clawee"'
try 1 'true; rm -Rf "$HOME/.clawee"'
try 1 'ls | rm --recursive "$HOME/.clawee"'
try 1 'rm -rf "$tmp/../x"'
try 1 'printf x; rm -rf "$HOME/.clawee"'
try 1 'want=1 rm -rf "$HOME"'
try 1 '/bin/rm -rf "$HOME"'
try 1 '\rm -rf "$HOME"'
try 1 '"rm" -rf "$HOME"'
try 1 "'rm' -rf \"\$HOME\""
try 0 'rm -rf "$tmp"'
try 1 'rm -rf "$tmp" "$HOME"'
try 1 'rm -rf "$tmp" $HOME'
try 1 'rm -rf "$tmp"/ "$HOME"'
try 1 'rm -rf "$tmp"; rm -rf "$HOME"'
try 1 'rm -rf "$tmp" && rm -rf ~'
try 1 'rm -rf "$tmp/x" && rm -rf ~'
try 1 'rm -rf "$tmp" || rm -rf "$HOME"'
try 1 'rm -rf "$tmp"|rm -rf "$HOME"'
try 0 "trap 'rm -rf \"\$tmp\"' EXIT"
[ "$status" = 0 ] && echo "ok   check rm targets mutants"
exit $status
