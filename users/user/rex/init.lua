-- Rex configuration, migrated from tmux, Herdr, Ghostty and kitty.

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

-- kitty (~/.config/kitty/kitty.conf)
rex.bind("cmd+up", "pane.resize", { direction = "up" })
rex.bind("cmd+down", "pane.resize", { direction = "down" })
rex.bind("cmd+right", "pane.resize", { direction = "left" })
rex.bind("cmd+left", "pane.resize", { direction = "right" })
rex.bind("ctrl+shift+enter", "pane.split", { direction = "auto" })
