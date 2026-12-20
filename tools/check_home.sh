#!/bin/sh
user="$(id -un)"
case "$user" in
  ""|*[!A-Za-z0-9._-]*) echo "refusing to run: cannot resolve the home of user $user" >&2; exit 2 ;;
esac
real="$(eval "cd ~$user" 2>/dev/null && pwd -P)" || real=""
if [ -z "$real" ]; then
  echo "refusing to run: cannot resolve the home of user $user" >&2
  exit 2
fi
if [ -z "${HOME:-}" ]; then
  echo "refusing to run with HOME unset: set HOME to a scratch folder" >&2
  exit 2
fi
mine="$(cd "$HOME" 2>/dev/null && pwd -P)" || mine=""
if [ -z "$mine" ]; then
  echo "refusing to run: HOME $HOME is not a directory" >&2
  exit 2
fi
if [ "$mine" = "$real" ]; then
  echo "refusing to run with HOME set to the real home $real: set HOME to a scratch folder" >&2
  exit 2
fi
