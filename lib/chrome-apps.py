"""Print the open Chrome app windows of a profile as JSON: [{"title", "url"}].

Usage: chrome-apps.py PROFILE_DIR

Chrome's session restore skips app windows (--app, and windows a site opens as
apps), so "facet windows save" reads their URLs here, from the newest
Sessions/Apps_* file. That is Chrome's SNSS format: "SNSS", a version, then
commands of (uint16 size, uint8 id, payload), appended as the session changes.
Replaying the few that matter gives each open tab's current page. The format is
Chrome's own and undocumented; on anything unexpected this prints [] and Facet
falls back to the app's base URL.
"""

import json
import struct
import sys
from pathlib import Path

SET_TAB_WINDOW = 0
UPDATE_TAB_NAVIGATION = 6
SET_SELECTED_NAVIGATION_INDEX = 7
TAB_CLOSED = 16
WINDOW_CLOSED = 17


class Pickle:
    """Reads a base::Pickle: a uint32 payload size, then 4-byte aligned fields."""

    def __init__(self, data):
        self.data = data
        self.pos = 4

    def int(self):
        (value,) = struct.unpack_from("<i", self.data, self.pos)
        self.pos += 4
        return value

    def _bytes(self, n):
        value = self.data[self.pos : self.pos + n]
        self.pos += (n + 3) & ~3
        return value

    def string(self):
        return self._bytes(self.int()).decode("utf-8", "replace")

    def string16(self):
        return self._bytes(2 * self.int()).decode("utf-16-le", "replace")


def open_app_tabs(path):
    data = path.read_bytes()
    if data[:4] != b"SNSS":
        return []
    tab_window, navigations, selected = {}, {}, {}
    closed_windows = set()
    pos = 8
    while pos + 3 <= len(data):
        (size,) = struct.unpack_from("<H", data, pos)
        command, payload = data[pos + 2], data[pos + 3 : pos + 2 + size]
        pos += 2 + size
        if command == SET_TAB_WINDOW and len(payload) >= 8:
            window, tab = struct.unpack_from("<ii", payload)
            tab_window[tab] = window
        elif command == UPDATE_TAB_NAVIGATION:
            pickle = Pickle(payload)
            tab, index = pickle.int(), pickle.int()
            url, title = pickle.string(), pickle.string16()
            navigations.setdefault(tab, {})[index] = (url, title)
        elif command == SET_SELECTED_NAVIGATION_INDEX and len(payload) >= 8:
            tab, index = struct.unpack_from("<ii", payload)
            selected[tab] = index
        elif command == TAB_CLOSED and len(payload) >= 4:
            tab_window.pop(struct.unpack_from("<i", payload)[0], None)
        elif command == WINDOW_CLOSED and len(payload) >= 4:
            closed_windows.add(struct.unpack_from("<i", payload)[0])
    tabs = []
    for tab, window in tab_window.items():
        entries = navigations.get(tab)
        if window in closed_windows or not entries:
            continue
        url, title = entries.get(selected.get(tab, max(entries)), entries[max(entries)])
        if url:
            tabs.append({"title": title, "url": url})
    return tabs


def main():
    sessions = sorted(Path(sys.argv[1], "Sessions").glob("Apps_*"))
    try:
        tabs = open_app_tabs(sessions[-1]) if sessions else []
    except (OSError, struct.error, IndexError, ValueError):
        tabs = []
    json.dump(tabs, sys.stdout)


if __name__ == "__main__":
    main()
