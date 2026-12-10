#!/bin/sh
: "${FAKE_CLAWEE_LOG:?set FAKE_CLAWEE_LOG to the file to record argv into}"
case "$*" in
  *" --help")
    [ -z "${FAKE_CLAWEE_HELP:-}" ] || cat "$FAKE_CLAWEE_HELP"
    exit 0
    ;;
esac
printf '%s\n' "$*" >> "$FAKE_CLAWEE_LOG"
[ -z "${FAKE_CLAWEE_STDOUT:-}" ] || cat "$FAKE_CLAWEE_STDOUT"
exit "${FAKE_CLAWEE_EXIT:-0}"
