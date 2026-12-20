#!/bin/sh
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
tmp="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/home" "$tmp/proj" "$tmp/elsewhere"
cp "$root/tools/fake-clawee.sh" "$tmp/bin/clawee"
chmod +x "$tmp/bin/clawee"
export PATH="$tmp/bin:$PATH"
export HOME="$tmp/home"
export CODEX_HOME="$tmp/codex"
export FAKE_CLAWEE_LOG="$tmp/argv.log"
: > "$FAKE_CLAWEE_LOG"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

sess=019a7c3e-5b1d-7e22-9f00-0123456789ab
tr="$CODEX_HOME/sessions/2026/11/26/rollout-$sess.jsonl"
start_event() { printf '{"session_id":"%s","cwd":"%s","transcript_path":%s,"hook_event_name":"SessionStart","source":"%s","model":"gpt-5","permission_mode":"default"}' "$sess" "$tmp/proj" "$1" "$2"; }

unset CLAWEE_SID
start_event "\"$tr\"" startup | sh "$here/hook.sh" SessionStart || fail "hook exited non-zero outside a session"
[ ! -s "$FAKE_CLAWEE_LOG" ] || fail "hook reported without CLAWEE_SID"

export CLAWEE_SID=abcdef0123456789abcdef0123456789
for src in startup resume clear compact fork; do
  (cd "$tmp/elsewhere" && start_event "\"$tr\"" "$src" | sh "$here/hook.sh" SessionStart) || fail "SessionStart $src exited non-zero"
done
(cd "$tmp/elsewhere" && start_event null startup | sh "$here/hook.sh" SessionStart) || fail "null transcript exited non-zero"
(cd "$tmp/elsewhere" && start_event '""' startup | sh "$here/hook.sh" SessionStart) || fail "empty transcript exited non-zero"
printf '{"session_id":"%s","cwd":"%s","hook_event_name":"SessionEnd","reason":"other"}' "$sess" "$tmp/proj" | sh "$here/hook.sh" SessionEnd || fail "SessionEnd exited non-zero"
report="sessions harness /$CLAWEE_SID codex $sess --start-dir $tmp/proj"
want="$report --transcript $tr
$report --transcript $tr
$report --transcript $tr
$report --transcript $tr
$report --transcript $tr
$report
$report"
got="$(cat "$FAKE_CLAWEE_LOG")"
[ "$got" = "$want" ] || { printf 'argv log:\n%s\nwant:\n%s\n' "$got" "$want" >&2; fail "argv mismatch"; }

: > "$FAKE_CLAWEE_LOG"
printf 'not json' | sh "$here/hook.sh" SessionStart || fail "non-JSON exited non-zero"
printf '{"session_id":"%s","source":"startup"}' "$sess" | sh "$here/hook.sh" SessionStart || fail "no cwd exited non-zero"
printf '{"session_id":"-x","cwd":"%s"}' "$tmp/proj" | sh "$here/hook.sh" SessionStart || fail "option-shaped id exited non-zero"
start_event null startup | FAKE_CLAWEE_EXIT=1 sh "$here/hook.sh" SessionStart || fail "hook propagated a refused call"
: > "$FAKE_CLAWEE_LOG"
start_event null startup | CLAWEE_BIN="$tmp/no-such-clawee" sh "$here/hook.sh" SessionStart || fail "hook failed without clawee"
[ ! -s "$FAKE_CLAWEE_LOG" ] || fail "hook reported when it must stay silent: $(cat "$FAKE_CLAWEE_LOG")"

hooks="$CODEX_HOME/hooks.json"
out="$(sh "$here/install.sh")" || fail "install exited non-zero"
case "$out" in *"/hooks"*) ;; *) fail "install did not tell the user to approve the hook in /hooks: $out" ;; esac
sh "$here/install.sh" >/dev/null || fail "second install exited non-zero"
jq -e --arg d "$here" '(.hooks | keys) == ["SessionStart"] and [.hooks.SessionStart[].hooks[].command] == [$d + "/hook.sh SessionStart"]' "$hooks" >/dev/null || fail "install did not add exactly one SessionStart hook"
sh "$here/uninstall.sh" >/dev/null || fail "uninstall exited non-zero"
sh "$here/uninstall.sh" >/dev/null || fail "second uninstall exited non-zero"
[ "$(cat "$hooks")" = "{}" ] || fail "uninstall left: $(cat "$hooks")"

cat > "$hooks" <<'JSON'
{"hooks": {"SessionStart": [{"matcher": "startup", "hooks": [{"type": "command", "command": "/opt/mine start"}]}], "Stop": [{"hooks": [{"type": "command", "command": "/opt/mine stop"}]}]}}
JSON
cp "$hooks" "$tmp/original.json"
sh "$here/install.sh" >/dev/null || fail "install over existing hooks exited non-zero"
[ -f "$hooks.clawee-bak" ] || fail "install kept no backup"
jq -e --arg d "$here" '[.hooks.Stop[].hooks[].command] == ["/opt/mine stop"] and [.hooks.SessionStart[].hooks[].command] == ["/opt/mine start", $d + "/hook.sh SessionStart"]' "$hooks" >/dev/null || fail "install over existing hooks did not keep them and add ours once"
sh "$here/uninstall.sh" >/dev/null || fail "uninstall over existing hooks exited non-zero"
[ "$(jq -S . "$hooks")" = "$(jq -S . "$tmp/original.json")" ] || fail "uninstall removed hooks install did not add"
spaced="$tmp/with space/codex"
mkdir -p "$tmp/with space"
cp -R "$here" "$spaced"
printf '{"hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"%s/hook.sh SessionStart"}]}]}}\n' "$spaced" > "$hooks"
sh "$spaced/install.sh" >/dev/null || fail "install from a folder with a space exited non-zero"
cmd="$(jq -r '[.hooks.SessionStart[].hooks[].command][-1]' "$hooks")"
: > "$FAKE_CLAWEE_LOG"
start_event null startup | sh -c "$cmd" || fail "installed command from a folder with a space failed: $cmd"
[ "$(cat "$FAKE_CLAWEE_LOG")" = "$report" ] || fail "installed command from a folder with a space did not report: $(cat "$FAKE_CLAWEE_LOG")"
sh "$spaced/uninstall.sh" >/dev/null || fail "uninstall from a folder with a space exited non-zero"
[ "$(cat "$hooks")" = "{}" ] || fail "uninstall left quoted or legacy hooks: $(cat "$hooks")"
sed "s|@DIR@|$spaced|g" "$root/tools/testdata/codex-hooks.json" > "$hooks"
cp "$hooks" "$tmp/fixture.json"
sh "$spaced/install.sh" >/dev/null || fail "install over a python-era hooks.json exited non-zero"
cmp -s "$hooks" "$tmp/fixture.json" || fail "install over a python-era hooks.json changed it: $(cat "$hooks")"
sh "$spaced/uninstall.sh" >/dev/null || fail "uninstall of a python-era hooks.json exited non-zero"
jq -e '. == {"hooks": {"Stop": [{"hooks": [{"type": "command", "command": "/opt/mine stop"}]}]}}' "$hooks" >/dev/null || fail "uninstall did not remove the python-era hook only: $(cat "$hooks")"
only_mine='. == {"hooks": {"Stop": [{"hooks": [{"type": "command", "command": "/opt/mine stop"}]}]}}'
utf8="$(locale -a 2>/dev/null | grep -i -m1 'utf-*8$')" || fail "no UTF-8 locale to test quoting under"
accent="$tmp/é/codex"
mkdir -p "$tmp/é"
cp -R "$here" "$accent"
sed "s|@DIR@|$accent|g" "$root/tools/testdata/codex-hooks.json" > "$hooks"
cp "$hooks" "$tmp/fixture.json"
LC_ALL="$utf8" sh "$accent/install.sh" >/dev/null 2>&1 || fail "install from a non-ASCII path exited non-zero"
cmp -s "$hooks" "$tmp/fixture.json" || fail "install from a non-ASCII path did not keep the quoted python-era hook: $(cat "$hooks")"
LC_ALL="$utf8" sh "$accent/uninstall.sh" >/dev/null 2>&1 || fail "uninstall from a non-ASCII path exited non-zero"
jq -e "$only_mine" "$hooks" >/dev/null || fail "uninstall from a non-ASCII path left the hook: $(cat "$hooks")"
sed -e "s|'@DIR@/hook.sh'|@DIR@/hook.sh|" -e "s|@DIR@|$spaced|g" "$root/tools/testdata/codex-hooks.json" > "$hooks"
sh "$spaced/uninstall.sh" >/dev/null 2>&1 || fail "uninstall of an unquoted python-era hook exited non-zero"
jq -e "$only_mine" "$hooks" >/dev/null || fail "uninstall left an unquoted python-era hook: $(cat "$hooks")"
sed -e "s|'@DIR@/hook.sh'|@DIR@/hook.sh|" -e "s|@DIR@|$spaced|g" "$root/tools/testdata/codex-hooks.json" > "$hooks"
sed "s|@DIR@|$spaced|g" "$root/tools/testdata/codex-hooks.json" > "$tmp/fixture.json"
sh "$spaced/install.sh" >/dev/null 2>&1 || fail "install over an unquoted python-era hook exited non-zero"
cmp -s "$hooks" "$tmp/fixture.json" || fail "install over an unquoted python-era hook did not leave one quoted hook: $(cat "$hooks")"
printf '{}\n' > "$tmp/real.json"
chmod 600 "$tmp/real.json"
mv "$hooks" "$tmp/saved.json"
ln -s "$tmp/real.json" "$hooks"
sh "$here/install.sh" >/dev/null 2>&1 || fail "install through a symlink exited non-zero"
[ -L "$hooks" ] && jq -e '.hooks.SessionStart | length == 1' "$tmp/real.json" >/dev/null || fail "install replaced the hooks.json symlink"
[ "$(ls -l "$tmp/real.json" | cut -c1-10)" = "-rw-------" ] || fail "install changed the hooks.json mode"
sh "$here/uninstall.sh" >/dev/null 2>&1 || fail "uninstall through a symlink exited non-zero"
[ -L "$hooks" ] && [ "$(cat "$tmp/real.json")" = "{}" ] || fail "uninstall replaced the hooks.json symlink"
[ "$(ls -l "$tmp/real.json" | cut -c1-10)" = "-rw-------" ] || fail "uninstall changed the hooks.json mode"
printf 'not json\n' > "$tmp/real.json"
sh "$here/install.sh" >/dev/null 2>&1 && fail "install over a non-JSON hooks.json succeeded"
[ "$(cat "$tmp/real.json")" = "not json" ] && [ -L "$hooks" ] || fail "install over a non-JSON hooks.json changed it"
rm -f "$hooks"
mv "$tmp/saved.json" "$hooks"

nojq="$(sh "$root/tools/path_without.sh" "$tmp/nojq" jq)"
: > "$FAKE_CLAWEE_LOG"
start_event "\"$tr\"" startup | PATH="$nojq" sh "$here/hook.sh" SessionStart || fail "SessionStart without jq exited non-zero"
[ ! -s "$FAKE_CLAWEE_LOG" ] || fail "SessionStart without jq reported: $(cat "$FAKE_CLAWEE_LOG")"
cp "$hooks" "$tmp/original.json"
rm -f "$hooks.clawee-bak"
if out="$(PATH="$nojq" sh "$here/install.sh" 2>&1 >/dev/null)"; then fail "install ran without jq"; fi
case "$out" in *"jq is required"*) ;; *) fail "install without jq did not say jq is required: $out" ;; esac
cmp -s "$hooks" "$tmp/original.json" && [ ! -e "$hooks.clawee-bak" ] || fail "install without jq touched files"
sh "$here/install.sh" >/dev/null || fail "install for the jq-less uninstall failed"
cp "$hooks" "$tmp/installed.json"
if out="$(PATH="$nojq" sh "$here/uninstall.sh" 2>&1 >/dev/null)"; then fail "uninstall ran without jq"; fi
case "$out" in *"jq is required"*) ;; *) fail "uninstall without jq did not say jq is required: $out" ;; esac
cmp -s "$hooks" "$tmp/installed.json" || fail "uninstall without jq changed hooks.json"
sh "$here/uninstall.sh" >/dev/null || fail "uninstall after the jq-less run failed"

: > "$FAKE_CLAWEE_LOG"
sh "$here/hook.sh" SessionStart </dev/null || fail "empty stdin exited non-zero"
printf '[1]' | sh "$here/hook.sh" SessionStart || fail "array event exited non-zero"
[ ! -s "$FAKE_CLAWEE_LOG" ] || fail "hook reported on an empty or non-object event: $(cat "$FAKE_CLAWEE_LOG")"
mkdir -p "$tmp/proj/été"
printf '{"session_id":"%s","cwd":"%s"}' "$sess" "$tmp/proj/été" | sh "$here/hook.sh" SessionStart
[ "$(cat "$FAKE_CLAWEE_LOG")" = "sessions harness /$CLAWEE_SID codex $sess --start-dir $tmp/proj/été" ] || fail "non-ASCII cwd not passed through: $(cat "$FAKE_CLAWEE_LOG")"
: > "$FAKE_CLAWEE_LOG"
(cd "$tmp" && printf '{"session_id":"%s","cwd":"proj"}' "$sess" | sh "$here/hook.sh" SessionStart)
[ "$(cat "$FAKE_CLAWEE_LOG")" = "sessions harness /$CLAWEE_SID codex $sess --start-dir $tmp/proj" ] || fail "relative cwd not made absolute: $(cat "$FAKE_CLAWEE_LOG")"

mkdir -p "$tmp/hang"
printf '#!/bin/sh\ncase "$*" in *harness*) sleep 60 & echo $! > "$FAKE_CHILD_PID"; wait ;; esac\n' > "$tmp/hang/clawee"
chmod +x "$tmp/hang/clawee"
began="$(date +%s)"
start_event null startup | FAKE_CHILD_PID="$tmp/child.pid" CLAWEE_BIN="$tmp/hang/clawee" sh "$here/hook.sh" SessionStart || fail "hook with a hung clawee exited non-zero"
[ $(( $(date +%s) - began )) -le 25 ] || fail "hook waited past its limit on a hung clawee"
sleep 1
[ -s "$tmp/child.pid" ] && ! kill -0 "$(cat "$tmp/child.pid")" 2>/dev/null || fail "hook left the hung clawee's child running"
[ ! -e "$HOME/.codex" ] || fail "install touched HOME/.codex with CODEX_HOME set"
pdecl="$HOME/.clawee/pty-prompt/codex.json"
rm -rf "$tmp/home/.clawee"
sh "$here/install.sh" >/dev/null 2>&1 || true
[ ! -e "$HOME/.clawee/pty-prompt" ] || fail_pty=1
[ -z "${fail_pty:-}" ] || { echo "FAIL: install wrote a pty-prompt declaration" >&2; exit 1; }
mkdir -p "$HOME/.clawee/pty-prompt"
printf 'keep\n' > "$pdecl"
sh "$here/uninstall.sh" >/dev/null 2>&1 || true
[ "$(cat "$pdecl")" = keep ] || { echo "FAIL: uninstall touched an existing pty-prompt declaration" >&2; exit 1; }
rm -rf "$tmp/home/.clawee"
echo "codex adapter: ok"
