# Minimal sidecar browser for yabai/tmux workflows.

config.load_autoconfig(False)

c.url.default_page = "qute://blank"
c.url.start_pages = ["qute://blank"]

c.tabs.show = "multiple"
c.tabs.position = "top"
c.statusbar.show = "in-mode"

c.content.autoplay = False
c.scrolling.smooth = False
c.window.hide_decoration = True
c.window.title_format = "{perc}{current_title}"

config.bind("<Ctrl-q>", "quit")
config.bind("xb", "config-cycle statusbar.show always in-mode")
config.bind("xt", "config-cycle tabs.show always multiple")
