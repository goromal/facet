pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Shell-wide UI state shared by components that don't reference each other.
Singleton {
    id: root

    property bool launcherOpen: false

    // Asks the bar on the focused monitor to toggle one of its dropdowns.
    signal panelRequested(string name)

    function toggleLauncher() {
        launcherOpen = !launcherOpen;
    }

    IpcHandler {
        target: "panel"

        // name: "quick" (quick settings) or "vitals" (sensor panel)
        function toggle(name: string): void {
            root.panelRequested(name);
        }
    }
}
