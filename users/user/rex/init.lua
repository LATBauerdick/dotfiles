-- Rex configuration, migrated from tmux and Ghostty; everything else is Rex's defaults.

-- tmux (~/.tmux.conf), prefix ctrl+a
rex.bind("ctrl+a>a", "pane.send_key", { key = "ctrl+a" })
rex.bind("ctrl+a>ctrl+a", "pane.send_key", { key = "ctrl+a" })
rex.bind("ctrl+a>c", "client.tab.new")
rex.bind("ctrl+a>shift+\\", "pane.split", { direction = "right" })
rex.bind("ctrl+a>shift+-", "pane.split", { direction = "down" })
rex.bind("ctrl+a>r", "client.config.reload")

-- Ghostty (~/.config/ghostty/myConfig)
rex.bind("shift+cmd+k", "client.scroll.page_up")
rex.bind("shift+cmd+j", "client.scroll.page_down")

