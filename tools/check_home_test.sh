#!/bin/sh
set -u
here="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
user="$(id -un)"
real="$(eval "cd ~$user" && pwd)"
[ -n "$real" ] && [ "$real" != "$tmp" ] || { echo "FAIL home-check: no passwd home for $user"; exit 1; }
ln -s "$real" "$tmp/link"
status=0
expect() {
  got="$3"
  [ "$got" = "$1" ] || { printf 'FAIL home-check %s: %s\n' "$2" "$got"; status=1; }
}
HOME="$tmp" sh "$here/check_home.sh" >/dev/null 2>&1; expect 0 scratch $?
HOME="" sh "$here/check_home.sh" >/dev/null 2>&1; expect 2 empty $?
env -u HOME sh "$here/check_home.sh" >/dev/null 2>&1; expect 2 unset $?
HOME="$real" sh "$here/check_home.sh" >/dev/null 2>&1; expect 2 real $?
HOME="$real/" sh "$here/check_home.sh" >/dev/null 2>&1; expect 2 slash $?
HOME="$tmp/link" sh "$here/check_home.sh" >/dev/null 2>&1; expect 2 symlink $?
[ "$status" = 0 ] && echo "ok   check home"
exit $status
