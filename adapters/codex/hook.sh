#!/bin/sh
event="${1:-}"
sid="${CLAWEE_SID:-}"
[ -n "$sid" ] || exit 0
clawee="${CLAWEE_BIN:-clawee}"
command -v "$clawee" >/dev/null 2>&1 || exit 0
[ "$event" = SessionStart ] || exit 0
command -v jq >/dev/null 2>&1 || exit 0

spawn() {
  if command -v setsid >/dev/null 2>&1; then
    setsid "$@" &
  else
    set -m 2>/dev/null
    "$@" &
    set +m 2>/dev/null
  fi
}

stop_tree() {
  for kid in $(pgrep -P "$1" 2>/dev/null); do
    stop_tree "$kid"
  done
  kill "$1" 2>/dev/null
}

limited() {
  deadline=$(( $(date +%s) + $1 ))
  shift
  spawn "$@" </dev/null >/dev/null 2>&1
  job=$!
  while kill -0 "$job" 2>/dev/null && [ "$(date +%s)" -lt "$deadline" ]; do
    sleep 0.1
  done
  if kill -0 "$job" 2>/dev/null; then
    stop_tree "$job"
    kill -TERM "-$job" 2>/dev/null
  fi
  wait "$job" 2>/dev/null
}

field() {
  printf '%s' "$payload" | jq -j "if type == \"object\" and (($1) | type) == \"string\" then ($1) + \".\" else empty end" 2>/dev/null
}

payload="$(cat 2>/dev/null)"
session="$(field .session_id)"
session="${session%.}"
start="$(field .cwd)"
start="${start%.}"
transcript="$(field .transcript_path)"
transcript="${transcript%.}"
[ -n "$session" ] && [ -n "$start" ] || exit 0
case "$session" in -*) exit 0 ;; esac
case "$start" in /*) ;; *) start="$PWD/$start" ;; esac
if [ -n "$transcript" ]; then
  limited 20 "$clawee" sessions harness "/$sid" codex "$session" --start-dir "$start" --transcript "$transcript" >/dev/null 2>&1
else
  limited 20 "$clawee" sessions harness "/$sid" codex "$session" --start-dir "$start" >/dev/null 2>&1
fi
exit 0
