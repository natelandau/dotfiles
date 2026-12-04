-- Rex configuration, migrated from Ghostty, Herdr and iTerm2.

-- Ghostty: ~/.config/ghostty/config
rex.bind("shift+cmd+enter", "pane.split", { direction = "auto" })
rex.bind("cmd+left", "pane.focus_previous")
rex.bind("cmd+right", "pane.focus_next")

-- Ghostty "split" key table. Ghostty entered it with ctrl+\ (activate_key_table),
-- which has no Rex counterpart, so nothing binds a key to enter this mode yet.
rex.bind("split/up", "pane.split", { direction = "up" })
rex.bind("split/down", "pane.split", { direction = "down" })
rex.bind("split/left", "pane.split", { direction = "left" })
rex.bind("split/right", "pane.split", { direction = "right" })
rex.bind("split/esc", "client.mode.exit")
