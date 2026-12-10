#!/bin/sh
real="$(python3 -c 'import os, pwd; print(os.path.realpath(pwd.getpwuid(os.getuid()).pw_dir))')"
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
