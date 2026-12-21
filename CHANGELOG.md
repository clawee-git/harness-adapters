# Changelog

## Unreleased

- `jq` replaces python3 as the one runtime dependency: every adapter's
  `install.sh` and `uninstall.sh` refuse without it before touching a file,
  and the hooks degrade without it (Notification signals `question` with no
  text; SessionStart/SessionEnd report nothing). `adapters/grok/ownership.py`
  is now `ownership.sh`; settings written by the old installers are still
  recognised and removed. Settings files now hold non-ASCII text raw rather
  than as `\uXXXX` escapes. `tools/check_home.sh` resolves the passwd home by
  tilde expansion.
- CONTRACT.md §5: wake order, the pty gates, the frame, the turn signal, the
  `pty-prompt` declaration, and `notify`-only in a person's session.
- claude-code: `install.sh` writes `~/.clawee/pty-prompt/claude-code.json`
  (`pty-prompt.sh`); the Notification hook passes `--notification-type` when
  the cli lists it. Codex, Grok and example declare none.
- `tools/fake-clawee.sh`: `--help` prints `$FAKE_CLAWEE_HELP` and is not logged.
