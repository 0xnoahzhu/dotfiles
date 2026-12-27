-- Rex configuration

-- Shift+Enter sends ESC + CR (matches Ghostty `shift+enter=text:\x1b\r`,
-- used for newline insertion in coding agents like Claude Code / Codex).
rex.bind("shift+enter", "com.superlogical.terminal.write", { data = "\27\r" })
