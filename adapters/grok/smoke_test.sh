#!/bin/sh
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
tmp="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/home" "$tmp/repo/pkg/sub"
cp "$root/tools/fake-clawee.sh" "$tmp/bin/clawee"
chmod +x "$tmp/bin/clawee"
export PATH="$tmp/bin:$PATH"
export HOME="$tmp/home"
unset GROK_HOME
export FAKE_CLAWEE_LOG="$tmp/argv.log"
: > "$FAKE_CLAWEE_LOG"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

sess=019a7c40-1111-7222-8333-0123456789ab
ws="$tmp/repo"
launch="$tmp/repo/pkg/sub"
start_event() { printf '{"hookEventName":"session_start","hook_event_name":"SessionStart","sessionId":"%s","cwd":"%s","workspaceRoot":"%s","timestamp":"2026-11-26T06:00:00Z","permissionMode":"default","source":"%s"}' "$sess" "$launch" "$ws" "$1"; }
grok_env() { GROK_HOOK_EVENT="$1" GROK_SESSION_ID="$sess" GROK_WORKSPACE_ROOT="$ws" CLAUDE_PROJECT_DIR="$ws"; export GROK_HOOK_EVENT GROK_SESSION_ID GROK_WORKSPACE_ROOT CLAUDE_PROJECT_DIR; }

unset CLAWEE_SID
start_event new | sh "$here/hook.sh" SessionStart || fail "hook exited non-zero outside a session"
[ ! -s "$FAKE_CLAWEE_LOG" ] || fail "hook reported without CLAWEE_SID"

export CLAWEE_SID=abcdef0123456789abcdef0123456789
for src in new load; do
  (cd "$ws" && grok_env session_start && start_event "$src" | sh "$here/hook.sh" SessionStart) || fail "SessionStart $src exited non-zero"
done
(cd "$ws" && grok_env session_start && printf '{"session_id":"%s","cwd":"%s","source":"new"}' "$sess" "$launch" | sh "$here/hook.sh" SessionStart) || fail "snake-case id exited non-zero"
report="sessions harness /$CLAWEE_SID grok $sess --start-dir $launch"
want="$report
$report
$report"
got="$(cat "$FAKE_CLAWEE_LOG")"
[ "$got" = "$want" ] || { printf 'argv log:\n%s\nwant:\n%s\n' "$got" "$want" >&2; fail "argv mismatch"; }

: > "$FAKE_CLAWEE_LOG"
for reason in exit quit logout other prompt_input_exit ""; do
  printf '{"hook_event_name":"SessionEnd","sessionId":"%s","cwd":"%s","reason":"%s"}' "$sess" "$launch" "$reason" | sh "$here/hook.sh" SessionEnd || fail "SessionEnd $reason exited non-zero"
done
printf '{"hook_event_name":"SessionEnd","sessionId":"%s","cwd":"%s"}' "$sess" "$launch" | sh "$here/hook.sh" SessionEnd || fail "SessionEnd with no reason exited non-zero"
printf '{"hook_event_name":"SessionEnd","sessionId":"child","subagentType":"explore","reason":"exit"}' | sh "$here/hook.sh" SessionEnd || fail "subagent SessionEnd exited non-zero"
printf '{"hook_event_name":"SessionStart","sessionId":"child","cwd":"%s","subagentType":"explore","source":"new"}' "$launch" | sh "$here/hook.sh" SessionStart || fail "subagent SessionStart exited non-zero"
printf 'not json' | sh "$here/hook.sh" SessionStart || fail "non-JSON exited non-zero"
printf '{"sessionId":"%s","source":"new"}' "$sess" | sh "$here/hook.sh" SessionStart || fail "no cwd exited non-zero"
printf '{"sessionId":"-x","cwd":"%s"}' "$launch" | sh "$here/hook.sh" SessionStart || fail "option-shaped id exited non-zero"
start_event new | CLAWEE_BIN="$tmp/no-such-clawee" sh "$here/hook.sh" SessionStart || fail "hook failed without clawee"
[ ! -s "$FAKE_CLAWEE_LOG" ] || fail "hook reported when it must stay silent: $(cat "$FAKE_CLAWEE_LOG")"
start_event new | FAKE_CLAWEE_EXIT=1 sh "$here/hook.sh" SessionStart || fail "hook propagated a refused call"

file="$HOME/.grok/hooks/clawee.json"
mkdir -p "$HOME/.grok/hooks"
printf '{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"/opt/mine"}]}]}}\n' > "$HOME/.grok/hooks/mine.json"
cp "$HOME/.grok/hooks/mine.json" "$tmp/mine.json"
sh "$here/install.sh" >/dev/null || fail "install exited non-zero"
sh "$here/install.sh" >/dev/null || fail "second install exited non-zero"
jq -e --arg d "$here" '(.hooks | keys) == ["SessionEnd", "SessionStart"] and all(.hooks | to_entries[]; [.value[].hooks[].command] == [$d + "/hook.sh " + .key]) and .hooks.SessionEnd[0].hooks[0].timeout >= 10' "$file" >/dev/null || fail "install did not write the clawee hook file"
cmp -s "$HOME/.grok/hooks/mine.json" "$tmp/mine.json" || fail "install touched another hook file"
sh "$here/uninstall.sh" >/dev/null || fail "uninstall exited non-zero"
sh "$here/uninstall.sh" >/dev/null || fail "second uninstall exited non-zero"
[ ! -e "$file" ] || fail "uninstall left the clawee hook file"
cmp -s "$HOME/.grok/hooks/mine.json" "$tmp/mine.json" || fail "uninstall touched another hook file"

printf '{"hooks":{}}\n' > "$file"
cp "$file" "$tmp/foreign.json"
out="$(sh "$here/uninstall.sh" 2>&1)" || fail "uninstall of a foreign clawee.json exited non-zero"
[ -f "$file" ] || fail "uninstall removed a clawee.json it did not write"
if out="$(sh "$here/install.sh" 2>&1)"; then fail "install overwrote a clawee.json it did not write"; fi
case "$out" in *"not written by this adapter"*) ;; *) fail "install refusal did not say why: $out" ;; esac
cmp -s "$file" "$tmp/foreign.json" || fail "install refusal changed the foreign file"
rm -f "$file"

spaced="$tmp/with space/grok"
mkdir -p "$tmp/with space"
cp -R "$here" "$spaced"
printf '{"hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"%s/hook.sh SessionStart"}]}],"SessionEnd":[{"hooks":[{"type":"command","command":"%s/hook.sh SessionEnd"}]}]}}\n' "$spaced" "$spaced" > "$file"
sh "$spaced/install.sh" >/dev/null || fail "install over its own legacy file exited non-zero"
cmd="$(jq -r '.hooks.SessionStart[0].hooks[0].command' "$file")"
: > "$FAKE_CLAWEE_LOG"
start_event new | sh -c "$cmd" || fail "installed command from a folder with a space failed: $cmd"
[ "$(cat "$FAKE_CLAWEE_LOG")" = "$report" ] || fail "installed command from a folder with a space did not report: $(cat "$FAKE_CLAWEE_LOG")"
sh "$spaced/uninstall.sh" >/dev/null || fail "uninstall from a folder with a space exited non-zero"
[ ! -e "$file" ] || fail "uninstall left the quoted hook file"
sed "s|@DIR@|$spaced|g" "$root/tools/testdata/grok-clawee.json" > "$file"
cp "$file" "$tmp/fixture.json"
sh "$spaced/install.sh" >/dev/null || fail "install over a python-era clawee.json exited non-zero"
cmp -s "$file" "$tmp/fixture.json" || fail "install over a python-era clawee.json changed it: $(cat "$file")"
sh "$spaced/uninstall.sh" >/dev/null || fail "uninstall of a python-era clawee.json exited non-zero"
[ ! -e "$file" ] || fail "uninstall left a python-era clawee.json"
utf8="$(locale -a 2>/dev/null | grep -i -m1 'utf-*8$')" || fail "no UTF-8 locale to test quoting under"
accent="$tmp/é/grok"
mkdir -p "$tmp/é"
cp -R "$here" "$accent"
sed "s|@DIR@|$accent|g" "$root/tools/testdata/grok-clawee.json" > "$file"
cp "$file" "$tmp/fixture.json"
LC_ALL="$utf8" sh "$accent/install.sh" >/dev/null 2>&1 || fail "install over a quoted non-ASCII python-era file was refused"
cmp -s "$file" "$tmp/fixture.json" || fail "install from a non-ASCII path changed the quoted python-era file: $(cat "$file")"
LC_ALL="$utf8" sh "$accent/uninstall.sh" >/dev/null 2>&1 || fail "uninstall from a non-ASCII path exited non-zero"
[ ! -e "$file" ] || fail "uninstall from a non-ASCII path did not recognise its quoted file"
sed -e "s|'@DIR@/hook.sh'|@DIR@/hook.sh|" -e "s|@DIR@|$spaced|g" "$root/tools/testdata/grok-clawee.json" > "$file"
sh "$spaced/uninstall.sh" >/dev/null 2>&1 || fail "uninstall of an unquoted python-era file exited non-zero"
[ ! -e "$file" ] || fail "uninstall did not recognise an unquoted python-era file"
sed -e "s|'@DIR@/hook.sh'|@DIR@/hook.sh|" -e "s|@DIR@|$spaced|g" "$root/tools/testdata/grok-clawee.json" > "$file"
sh "$spaced/install.sh" >/dev/null 2>&1 || fail "install over an unquoted python-era file was refused"
sed "s|@DIR@|$spaced|g" "$root/tools/testdata/grok-clawee.json" > "$tmp/fixture.json"
cmp -s "$file" "$tmp/fixture.json" || fail "install over an unquoted python-era file did not write the quoted form: $(cat "$file")"
chmod 600 "$file"
mv "$file" "$tmp/real.json"
ln -s "$tmp/real.json" "$file"
sh "$spaced/install.sh" >/dev/null 2>&1 || fail "install through a symlink exited non-zero"
[ -L "$file" ] && cmp -s "$tmp/real.json" "$tmp/fixture.json" || fail "install replaced the clawee.json symlink"
[ "$(ls -l "$tmp/real.json" | cut -c1-10)" = "-rw-------" ] || fail "install changed the clawee.json mode"
rm -f "$file" "$tmp/real.json"
printf '{"hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"%s/hook.sh SessionStart"}]}]}}\n' "$spaced" > "$file"
cp "$file" "$tmp/foreign.json"
sh "$spaced/uninstall.sh" >/dev/null 2>&1 || fail "uninstall of a half file exited non-zero"
cmp -s "$file" "$tmp/foreign.json" || fail "uninstall removed a file with only one of its hooks"
printf 'not json' > "$file"
sh "$spaced/uninstall.sh" >/dev/null 2>&1 || fail "uninstall of a non-JSON file exited non-zero"
[ -f "$file" ] || fail "uninstall removed a non-JSON clawee.json"
rm -f "$file"

nojq="$(sh "$root/tools/path_without.sh" "$tmp/nojq" jq)"
: > "$FAKE_CLAWEE_LOG"
start_event new | PATH="$nojq" sh "$here/hook.sh" SessionStart || fail "SessionStart without jq exited non-zero"
printf '{"reason":"exit"}' | PATH="$nojq" sh "$here/hook.sh" SessionEnd || fail "SessionEnd without jq exited non-zero"
[ ! -s "$FAKE_CLAWEE_LOG" ] || fail "hook without jq reported: $(cat "$FAKE_CLAWEE_LOG")"
if out="$(PATH="$nojq" sh "$here/install.sh" 2>&1 >/dev/null)"; then fail "install ran without jq"; fi
case "$out" in *"jq is required"*) ;; *) fail "install without jq did not say jq is required: $out" ;; esac
[ ! -e "$file" ] || fail "install without jq wrote the hook file"
sh "$here/install.sh" >/dev/null || fail "install for the jq-less uninstall failed"
if out="$(PATH="$nojq" sh "$here/uninstall.sh" 2>&1 >/dev/null)"; then fail "uninstall ran without jq"; fi
case "$out" in *"jq is required"*) ;; *) fail "uninstall without jq did not say jq is required: $out" ;; esac
[ -f "$file" ] || fail "uninstall without jq removed the hook file"
sh "$here/uninstall.sh" >/dev/null || fail "uninstall after the jq-less run failed"

: > "$FAKE_CLAWEE_LOG"
sh "$here/hook.sh" SessionStart </dev/null || fail "empty stdin exited non-zero"
printf '[1]' | sh "$here/hook.sh" SessionStart || fail "array event exited non-zero"
[ ! -s "$FAKE_CLAWEE_LOG" ] || fail "hook reported on an empty or non-object event: $(cat "$FAKE_CLAWEE_LOG")"
mkdir -p "$tmp/hang"
printf '#!/bin/sh\ncase "$*" in *harness*) sleep 60 & echo $! > "$FAKE_CHILD_PID"; wait ;; esac\n' > "$tmp/hang/clawee"
chmod +x "$tmp/hang/clawee"
began="$(date +%s)"
start_event new | FAKE_CHILD_PID="$tmp/child.pid" CLAWEE_BIN="$tmp/hang/clawee" sh "$here/hook.sh" SessionStart || fail "hook with a hung clawee exited non-zero"
[ $(( $(date +%s) - began )) -le 12 ] || fail "hook waited past its limit on a hung clawee"
sleep 1
[ -s "$tmp/child.pid" ] && ! kill -0 "$(cat "$tmp/child.pid")" 2>/dev/null || fail "hook left the hung clawee's child running"

export GROK_HOME="$tmp/grokhome"
sh "$here/install.sh" >/dev/null || fail "install under GROK_HOME exited non-zero"
[ -f "$GROK_HOME/hooks/clawee.json" ] || fail "install ignored GROK_HOME"
[ ! -e "$file" ] || fail "install wrote HOME/.grok with GROK_HOME set"
sh "$here/uninstall.sh" >/dev/null || fail "uninstall under GROK_HOME exited non-zero"
[ ! -e "$GROK_HOME/hooks/clawee.json" ] || fail "uninstall under GROK_HOME left the file"
pdecl="$HOME/.clawee/pty-prompt/grok.json"
rm -rf "$tmp/home/.clawee"
sh "$here/install.sh" >/dev/null 2>&1 || true
[ ! -e "$HOME/.clawee/pty-prompt" ] || fail_pty=1
[ -z "${fail_pty:-}" ] || { echo "FAIL: install wrote a pty-prompt declaration" >&2; exit 1; }
mkdir -p "$HOME/.clawee/pty-prompt"
printf 'keep\n' > "$pdecl"
sh "$here/uninstall.sh" >/dev/null 2>&1 || true
[ "$(cat "$pdecl")" = keep ] || { echo "FAIL: uninstall touched an existing pty-prompt declaration" >&2; exit 1; }
rm -rf "$tmp/home/.clawee"
echo "grok adapter: ok"
