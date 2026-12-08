# Changelog

## Unreleased

- CONTRACT.md §5: wake order, the pty gates, the frame, the turn signal, the
  `pty-prompt` declaration, and `notify`-only in a person's session.
- claude-code: `install.sh` writes `~/.clawee/pty-prompt/claude-code.json`
  (`pty-prompt.sh`); the Notification hook passes `--notification-type` when
  the cli lists it. Codex, Grok and example declare none.
- `tools/fake-clawee.sh`: `--help` prints `$FAKE_CLAWEE_HELP` and is not logged.
