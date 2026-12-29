"""Terminator plugin: facet's terminal colors, kept in step with `facet theme`.

`facet` writes the selected theme's part of colors.json to the runtime dir. Its settings
replace those of the default profile, in memory only. In cyan, and outside a Facet
session, where the file doesn't exist, the profile stays as configured.
"""
import json
import os

from gi.repository import Gio, GLib
from terminatorlib import plugin
from terminatorlib.config import ConfigBase
from terminatorlib.terminator import Terminator

AVAILABLE = ["FacetTheme"]
COLORS = os.path.join(GLib.get_user_runtime_dir(), "facet-gtk", "terminator.json")


class FacetTheme(plugin.Plugin):
    capabilities = ["theme"]

    def __init__(self):
        plugin.Plugin.__init__(self)
        self.configured = {}
        self.apply()
        self.monitor = Gio.File.new_for_path(COLORS).monitor_file(Gio.FileMonitorFlags.NONE, None)
        self.monitor.connect("changed", self.changed)

    def apply(self):
        self.restore()
        try:
            with open(COLORS) as f:
                colors = json.load(f)
        except (OSError, ValueError):
            return
        profile = ConfigBase().profiles["default"]
        self.configured = {key: profile[key] for key in colors}
        profile.update(colors)

    def restore(self):
        ConfigBase().profiles["default"].update(self.configured)
        self.configured = {}

    def changed(self, *_args):
        self.apply()
        terminator = Terminator()
        terminator.reconfigure()
        # Terminator recolors the strips above the terminals only when the focus moves.
        focused = next((t for t in terminator.terminals if t.vte.has_focus()), "window-focus-out")
        for terminal in terminator.terminals:
            terminal.titlebar.update(focused)

    def unload(self):
        # Terminator reloads its plugins for every new terminal.
        self.monitor.cancel()
        self.restore()
