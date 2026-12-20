#!/bin/sh
event="${1:-}"
sid="${CLAWEE_SID:-}"
[ -n "$sid" ] || exit 0
clawee="${CLAWEE_BIN:-clawee}"
command -v "$clawee" >/dev/null 2>&1 || exit 0

spawn() {
  if command -v setsid >/dev/null 2>&1; then
    setsid "$@" &
  else
    set -m 2>/dev/null
    "$@" &
    set +m 2>/dev/null
  fi
}

detach() {
  if command -v setsid >/dev/null 2>&1; then
    setsid sh -c '"$@" </dev/null >/dev/null 2>&1 &' sh "$@"
  else
    spawn "$@" </dev/null >/dev/null 2>&1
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

lists_flag() {
  helpout="$(mktemp 2>/dev/null)" || return 1
  spawn "$clawee" sessions signal --help >"$helpout" 2>&1 </dev/null
  probe=$!
  n=0
  while kill -0 "$probe" 2>/dev/null && [ "$n" -lt 30 ]; do
    sleep 0.1
    n=$((n + 1))
  done
  if kill -0 "$probe" 2>/dev/null; then
    stop_tree "$probe"
    kill -TERM "-$probe" 2>/dev/null
    wait "$probe" 2>/dev/null
    rm -f "$helpout"
    return 1
  fi
  grep -q -e '--notification-type' "$helpout"
  found=$?
  rm -f "$helpout"
  return $found
}

field() {
  printf '%s' "$payload" | jq -j "if type == \"object\" and (($1) | type) == \"string\" then ($1) + \".\" else empty end" 2>/dev/null
}

session_start() {
  session="$(field .session_id)"
  session="${session%.}"
  transcript="$(field .transcript_path)"
  transcript="${transcript%.}"
  start="${CLAUDE_PROJECT_DIR:-}"
  [ -n "$session" ] && [ -n "$start" ] || return 0
  case "$session" in -*) return 0 ;; esac
  case "$start" in /*) ;; *) start="$PWD/$start" ;; esac
  if [ -n "$transcript" ]; then
    limited 20 "$clawee" sessions harness "/$sid" claude-code "$session" --start-dir "$start" --transcript "$transcript"
  else
    limited 20 "$clawee" sessions harness "/$sid" claude-code "$session" --start-dir "$start"
  fi
}

session_end() {
  reason="$(field .reason)"
  case "${reason%.}" in
    prompt_input_exit|logout) ;;
    *) return 0 ;;
  esac
  detach nohup "$clawee" sessions harness "/$sid" claude-code --clear
}

kind=""
text=""
case "$event" in
  UserPromptSubmit)
    frames="$("$clawee" message inbox --pending --format prompt 2>/dev/null)" || exit 0
    [ -z "$frames" ] || printf '%s\n' "$frames"
    exit 0
    ;;
  SessionStart|SessionEnd)
    [ -z "${GROK_HOOK_EVENT:-}" ] || exit 0
    command -v jq >/dev/null 2>&1 || exit 0
    payload="$(cat 2>/dev/null)"
    if [ "$event" = SessionStart ]; then
      session_start >/dev/null 2>&1
    else
      session_end >/dev/null 2>&1
    fi
    exit 0
    ;;
  Stop)
    kind="done"
    ;;
  Notification)
    payload="$(cat 2>/dev/null)"
    parsed=""
    if command -v jq >/dev/null 2>&1; then
      parsed="$(printf '%s' "$payload" | jq -r '
        (if type == "object" then . else {} end) as $e
        | ($e.notification_type // "" | tostring) as $t
        | (if $t == "permission_prompt" then "permission" else "question" end),
          ($e.message // "" | tostring | gsub("\n"; " ") | sub("^\\s+"; "") | sub("\\s+$"; "") | .[0:200]),
          (if ($t | test("^[a-z0-9_]{1,64}$")) and ($t | test("[a-z]")) then $t else "" end)
      ' 2>/dev/null)"
    fi
    kind="$(printf '%s\n' "$parsed" | sed -n 1p)"
    text="$(printf '%s\n' "$parsed" | sed -n 2p)"
    ntype="$(printf '%s\n' "$parsed" | sed -n 3p)"
    [ -n "$kind" ] || kind="question"
    if [ -n "$ntype" ] && lists_flag 2>/dev/null; then
      flag="--notification-type"
    else
      ntype=""
    fi
    ;;
  *)
    exit 0
    ;;
esac

if [ -n "${ntype:-}" ]; then
  "$clawee" sessions signal "$flag" "$ntype" "/$sid" "$kind" ${text:+"$text"} >/dev/null 2>&1 || true
elif [ -n "$text" ]; then
  "$clawee" sessions signal "/$sid" "$kind" "$text" >/dev/null 2>&1 || true
else
  "$clawee" sessions signal "/$sid" "$kind" >/dev/null 2>&1 || true
fi
exit 0
