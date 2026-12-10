#!/bin/sh
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home"
mkdir -p "$HOME"
mkdir -p "$tmp/bin" && cp "$root/tools/fake-clawee.sh" "$tmp/bin/clawee" && chmod +x "$tmp/bin/clawee"
export PATH="$tmp/bin:$PATH" FAKE_CLAWEE_LOG="$tmp/argv.log" CLAWEE_SID=0123456789abcdef0123456789abcdef
: > "$FAKE_CLAWEE_LOG"
sh "$here/hook.sh" question "what next?"
[ "$(cat "$FAKE_CLAWEE_LOG")" = "sessions signal /$CLAWEE_SID question what next?" ] || { cat "$FAKE_CLAWEE_LOG" >&2; echo "FAIL: argv mismatch" >&2; exit 1; }
pdecl="$HOME/.clawee/pty-prompt/example.json"
rm -rf "$tmp/home/.clawee"
sh "$here/install.sh" >/dev/null 2>&1 || true
[ ! -e "$HOME/.clawee/pty-prompt" ] || fail_pty=1
[ -z "${fail_pty:-}" ] || { echo "FAIL: install wrote a pty-prompt declaration" >&2; exit 1; }
mkdir -p "$HOME/.clawee/pty-prompt"
printf 'keep\n' > "$pdecl"
sh "$here/uninstall.sh" >/dev/null 2>&1 || true
[ "$(cat "$pdecl")" = keep ] || { echo "FAIL: uninstall touched an existing pty-prompt declaration" >&2; exit 1; }
rm -rf "$tmp/home/.clawee"
echo "example adapter: ok"
